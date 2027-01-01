module Maschine
  module Bayes
    class Category
      def initialize
        @words = Hash(String, Float64).new(0.0)
        @word_count = 0.0
      end

      def words
        @words
      end

      def word_count
        @word_count
      end

      def word_count=(val)
        @word_count = val
      end
    end

    class BayesClassifier
      # If *normalise* is true (the default), words are lowercased and
      # punctuation is removed before training and classifying, so "Fence,"
      # and "fence" are the same word.
      def initialize(@categories_names : Array(String), @normalise : Bool = true)
        @categories = {} of String => Category
        @category_counts = Hash(String, Float64).new(0.0)
        @priors = nil.as(Hash(String, Float64)?)
        categories_names.each do |name|
          @categories[name] = Category.new
        end
      end

      def categories
        @categories
      end

      def category_counts
        @category_counts
      end

      # The prior probabilities set by `priors=`, or nil if they are learned
      # from the training data.
      def priors
        @priors
      end

      # Sets fixed prior probabilities for the categories, instead of learning
      # them from how often each category was trained. This is useful when the
      # training data is not representative of the text being classified.
      #
      # Values are relative weights, and are scaled to sum to 1. Every
      # category must be given a positive value. Pass nil to go back to
      # learning the priors from the training data.
      def priors=(priors : Hash(String, Float64)?)
        if priors
          unknown = priors.keys - @categories.keys
          raise ArgumentError.new("unknown categories in priors: #{unknown.join(", ")}") unless unknown.empty?

          missing = @categories.keys - priors.keys
          raise ArgumentError.new("no priors for categories: #{missing.join(", ")}") unless missing.empty?

          priors.each do |name, value|
            unless value.finite? && value > 0
              raise ArgumentError.new("prior for #{name} must be positive (#{value})")
            end
          end

          total = priors.values.sum
          priors = priors.transform_values { |v| v / total }
        end
        @priors = priors
      end

      # Trains *category* with *text*. *weight* sets how much this example
      # counts, relative to others: 2.0 counts as much as training the same
      # text twice, and 0.5 half as much.
      def train(category : String, text : String, weight : Float64 = 1.0)
        unless weight.finite? && weight > 0
          raise ArgumentError.new("weight must be positive (#{weight})")
        end

        cat = @categories[category]
        @category_counts[category] += weight
        count_words_occurence(text).each do |word, count|
          cat.words[word] += count * weight
          cat.word_count += count * weight
        end
      end

      # Returns the log probability of each category for the given text.
      #
      # Uses multinomial naive Bayes with add-one (Laplace) smoothing. Priors
      # are those set with `priors=`, or otherwise learned from the training
      # weights, also with add-one smoothing. Words
      # not seen in any training text are ignored: they carry no information
      # about the category, and counting them biases the result towards the
      # categories with the least training text.
      def classifications(text)
        score = {} of String => Float64
        word_hash = count_words_occurence(text)
        training_count = @category_counts.values.sum
        priors = @priors
        vocabulary = Set(String).new
        @categories.each_value { |category| vocabulary.concat(category.words.keys) }

        @categories.each do |category_name, category|
          total = category.word_count + vocabulary.size
          s = if priors
                Math.log(priors[category_name])
              else
                Math.log((@category_counts[category_name] + 1) / (training_count + @categories.size))
              end
          word_hash.each do |word, count|
            next unless vocabulary.includes?(word)

            s += count * Math.log((category.words[word] + 1) / total)
          end
          score[category_name] = s
        end
        score
      end

      def classify_with_score(text : String)
        classifications(text).map { |k, v| {k => -v} }.sort_by! { |a| a.values[0] }[0]
      end

      def classify(text : String)
        classify_with_score(text).keys.first
      end

      def count_words_occurence(text)
        hash = Hash(String, Int32).new(0)
        words(text).each do |word|
          hash[word] += 1
        end
        hash
      end

      # Splits text into words. When normalising, apostrophes are dropped
      # (so "don't" becomes "dont"), any other character that isn't a letter
      # or digit separates words, and words are lowercased.
      def words(text) : Array(String)
        if @normalise
          text.gsub(/['’`]/, "").downcase.split(/[^\p{L}\p{N}]+/, remove_empty: true)
        else
          text.split(" ", remove_empty: true)
        end
      end
    end
  end
end

