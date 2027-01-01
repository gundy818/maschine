require "./spec_helper"

describe Maschine::Bayes::BayesClassifier do

  describe "initialisation" do
    categories = [
      "cat 1",
      "cat 2"
      ]

    classifier = Maschine::Bayes::BayesClassifier.new(categories)
    classifier.categories.size.should eq categories.size


    it "creates categories" do
      categories.each do |cat|
        classifier.categories.has_key?(cat).should be_true
      end
    end

    it "sets category counts to zero" do
      categories.each do |cat|
        classifier.category_counts[cat].should eq 0
      end
    end
  end

  describe "#train" do
    categories = [
      "AAA",
      "BBB"
      ]

    it "trains a category" do
      classifier = Maschine::Bayes::BayesClassifier.new(categories)
      classifier.train("AAA", "cat")
      classifier.category_counts["AAA"].should eq 1

      cat = classifier.categories["AAA"]
      cat.words["cat"].should eq 1
      cat.word_count.should eq 1

      classifier.train("AAA", "cat beaver")
      cat.words["cat"].should eq 2
      cat.words["beaver"].should eq 1
      cat.word_count.should eq 3
    end
  end

  describe "#classifications" do
    # a large common category, a medium one, and a single rare one
    classifier = Maschine::Bayes::BayesClassifier.new(["1", "10", "99"])
    50.times { |i| classifier.train("1", "buy milk and bread from the shop number #{i}") }
    10.times { |i| classifier.train("10", "fix the garden fence and gate part #{i}") }
    classifier.train("99", "file tax")

    it "uses the most common category for unfamiliar text" do
      classifier.classify("call mum tonight").should eq "1"
    end

    it "does not favour small categories for partly unfamiliar text" do
      classifier.classify("buy more milk").should eq "1"
    end

    it "still finds a rare category from its words" do
      classifier.classify("file tax return").should eq "99"
    end

    it "finds a medium category from its words" do
      classifier.classify("fix the fence").should eq "10"
    end

    it "gives equal scores to all unfamiliar words" do
      classifier.classifications("zzz").should eq classifier.classifications("yyy qqq")
    end

    it "handles a category with no training" do
      empty = Maschine::Bayes::BayesClassifier.new(["AAA", "BBB"])
      empty.train("AAA", "cat")
      empty.classifications("cat")["BBB"].finite?.should be_true
      empty.classify("cat").should eq "AAA"
    end
  end

  describe "#classify_with_score" do
    categories = [
      "AAA",
      "BBB"
      ]

    classifier = Maschine::Bayes::BayesClassifier.new(categories)
    classifier.train("AAA", "cat")
    classifier.train("AAA", "cat beaver")
    classifier.train("BBB", "dog")

    it "recognises a cat" do
      result = classifier.classify_with_score("a cat")
      result.has_key?("AAA").should be_true
      # -log(P(AAA) * P(cat|AAA)) = -log(3/5 * 3/6); "a" is unseen so ignored
      result["AAA"].should be_close(-Math.log(0.6 * 0.5), 1e-9)
    end

    it "recognises a dog" do
      result = classifier.classify_with_score("a dog")
      result.has_key?("BBB").should be_true
      # -log(P(BBB) * P(dog|BBB)) = -log(2/5 * 2/4)
      result["BBB"].should be_close(-Math.log(0.4 * 0.5), 1e-9)
    end
  end

  describe "#classify" do
    categories = [
      "AAA",
      "BBB"
      ]

    classifier = Maschine::Bayes::BayesClassifier.new(categories)
    classifier.train("AAA", "cat")
    classifier.train("AAA", "cat beaver")
    classifier.train("BBB", "dog")

    it "recognises a cat" do
      result = classifier.classify("a cat")
      result.should eq "AAA"
    end

    it "recognises a dog" do
      result = classifier.classify("a dog")
      result.should eq "BBB"
    end
  end

  describe "#count_words_occurence" do
    classifier = Maschine::Bayes::BayesClassifier.new([] of String)

    it "handles empty string" do
      occ = classifier.count_words_occurence("")
      occ.size.should eq 0
    end

    it "handles duplicate words" do
      occ = classifier.count_words_occurence("aaa b aaa b aaa cc")
      occ.size.should eq 3
      occ["aaa"].should eq 3
      occ["b"].should eq 2
      occ["cc"].should eq 1
    end

    it "ignores case" do
      occ = classifier.count_words_occurence("a bb ccc A BB CCC")
      occ.size.should eq 3
      occ["a"].should eq 2
      occ["bb"].should eq 2
      occ["ccc"].should eq 2
    end

    it "strips punctuation" do
      occ = classifier.count_words_occurence("Fix the fence, then (maybe) the gate! #diy #pri:5 don't")
      occ.keys.sort!.should eq ["diy", "dont", "fence", "fix", "gate", "maybe", "pri", "the", "then", "5"].sort!
      occ["the"].should eq 2
    end

    it "handles text with no words" do
      classifier.count_words_occurence("  --- !! ").size.should eq 0
    end

    it "keeps non-ASCII letters" do
      classifier.count_words_occurence("Café ÉTÉ").keys.should eq ["café", "été"]
    end

    it "is case sensitive when not normalising" do
      raw = Maschine::Bayes::BayesClassifier.new([] of String, normalise: false)
      occ = raw.count_words_occurence("a bb ccc A BB CCC fence,")
      occ.size.should eq 7
      occ["A"].should eq 1
      occ["fence,"].should eq 1
    end
  end
end

