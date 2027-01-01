module Maschine
  module Bayes
    class Category
      def initialize
        @words = Hash(String, Int32).new(0)
        @word_count = 0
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
        @category_counts = Hash(String, Int32).new(0)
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

      def train(category : String, text : String)
        @category_counts[category] += 1
        count_words_occurence(text).each do |word, count|
          @categories[category].words[word] += count
          @categories[category].word_count = @categories[category].word_count += count
        end
      end

      # Returns the log probability of each category for the given text.
      #
      # Uses multinomial naive Bayes with add-one (Laplace) smoothing. Words
      # not seen in any training text are ignored: they carry no information
      # about the category, and counting them biases the result towards the
      # categories with the least training text.
      def classifications(text)
        score = {} of String => Float64
        word_hash = count_words_occurence(text)
        training_count = @category_counts.values.sum.to_f
        vocabulary = Set(String).new
        @categories.each_value { |category| vocabulary.concat(category.words.keys) }

        @categories.each do |category_name, category|
          total = (category.word_count + vocabulary.size).to_f
          s = Math.log((@category_counts[category_name] + 1) / (training_count + @categories.size))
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

