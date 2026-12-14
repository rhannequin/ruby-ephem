# frozen_string_literal: true

require "ephem/tasks/comparison"

RSpec.describe Ephem::Tasks::Comparison do
  describe Ephem::Tasks::Comparison::Statistics do
    describe ".from" do
      it "computes the largest, root mean square and 99th percentile errors" do
        statistics = described_class.from([3.0, 0.0, 4.0])

        expect(statistics.count).to eq(3)
        expect(statistics.max).to eq(4.0)
        expect(statistics.rms).to be_within(1e-12).of(Math.sqrt(25.0 / 3))
        expect(statistics.p99).to eq(4.0)
      end

      it "has no values without errors" do
        statistics = described_class.from([])

        expect(statistics.count).to eq(0)
        expect(statistics.max).to be_nil
      end
    end
  end

  describe "#passed?" do
    it "is true when every quantity is within its tolerance" do
      comparison = described_class.new([
        build_result(position_max: 0.0, velocity_max: 1e-9)
      ])

      expect(comparison.passed?).to be true
    end

    it "is false when a quantity is beyond its tolerance" do
      comparison = described_class.new([
        build_result(position_max: 0.0, velocity_max: 1e-9),
        build_result(position_max: 0.0, velocity_max: 3e-9)
      ])

      expect(comparison.passed?).to be false
    end

    it "is false without results" do
      expect(described_class.new([]).passed?).to be false
    end

    it "is false when a result has no rows" do
      result = build_result(position_max: 0.0, velocity_max: 1e-9)
      result.count = 0

      expect(described_class.new([result]).passed?).to be false
    end
  end

  def build_result(position_max:, velocity_max:)
    Ephem::Tasks::Comparison::Result.new(
      body: 1,
      count: 1,
      quantities: {
        position: build_quantity(position_max, 0.0),
        velocity: build_quantity(velocity_max, 2e-9)
      }
    )
  end

  def build_quantity(max, tolerance)
    Ephem::Tasks::Comparison::Quantity.new(
      unit: "km",
      statistics: Ephem::Tasks::Comparison::Statistics.from([max]),
      tolerance: tolerance
    )
  end
end
