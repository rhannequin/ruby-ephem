# frozen_string_literal: true

require "tmpdir"
require "ephem/tasks/accuracy_report"

RSpec.describe Ephem::Tasks::AccuracyReport do
  describe "#to_h" do
    it "describes the subject of the report" do
      report = described_class.new(generated_at: Time.utc(2026, 12, 7, 9))

      data = report.to_h

      expect(data[:schema_version]).to eq(1)
      expect(data[:generated_at]).to eq("2026-12-07T09:00:00Z")
      expect(data[:subject]).to include(
        name: "ephem",
        version: Ephem::VERSION,
        ruby: RUBY_VERSION
      )
      expect(data[:subject][:dependencies]).to have_key("zlib")
    end

    it "reports a jplephem check for each kernel" do
      report = described_class.new
      report.add_jplephem("de430t", [comparison(body: 1, unit: "km/d")])

      check = report.to_h[:checks].first

      expect(check).to include(
        name: "jplephem_de430t",
        description: "DE430t against jplephem, every day from 2000 to 2050, " \
          "relative to the Solar System Barycenter",
        within_tolerance: true
      )
      expect(check[:reference]).to include(
        name: "jplephem",
        fixture: "lib/ephem/tasks/data/jplephem_2000_de430t_*.csv"
      )
      expect(check[:configuration]).to eq(
        kernel: "lib/ephem/tasks/kernels/de430t_excerpt.bsp",
        center: "solar_system_barycenter",
        timescale: "TDB"
      )
      expect(check[:results].first).to include(
        body: "mercury_barycenter",
        naif_id: 1,
        count: 2,
        within_tolerance: true
      )
      expect(check[:results].first[:quantities][:velocity]).to eq(
        unit: "km/d",
        per_component: true,
        max: 1.23457e-10,
        rms: 1.23457e-10,
        p99: 1.23457e-10,
        tolerance: 2e-9
      )
    end

    it "reports the testpo check with the bodies of the file" do
      report = described_class.new
      report.add_testpo("inpop21a", comparison(body: 301, unit: "au/d"))

      check = report.to_h[:checks].first

      expect(check).to include(
        name: "testpo_inpop21a",
        description: "INPOP21a against the IMCCE testpo file, 2000 to 2050, " \
          "grouped by target body over every center of the file"
      )
      expect(check[:reference][:fixture])
        .to eq("lib/ephem/tasks/data/testpo.INPOP21A_TDB")
      expect(check[:results].first[:body]).to eq("moon")
    end

    it "is incomplete when a check raised" do
      report = described_class.new
      report.add_testpo_error("inpop21a", Ephem::Error.new("boom"))
      report.finish

      data = report.to_h

      expect(data[:complete]).to be false
      expect(data[:checks].first).to include(
        name: "testpo_inpop21a",
        error: "Ephem::Error: boom"
      )
    end

    it "is incomplete until it is finished" do
      report = described_class.new
      report.add_jplephem("de405", [comparison(body: 1, unit: "km/d")])

      expect(report.to_h[:complete]).to be false

      report.finish

      expect(report.to_h[:complete]).to be true
    end

    it "keeps the results of a kernel next to the errors of some targets" do
      report = described_class.new
      report.add_jplephem(
        "de421",
        [comparison(body: 1, unit: "km/d")],
        errors: {
          "7" => Errno::ENOENT.new("de421_7.csv"),
          "8" => Ephem::Error.new("boom")
        }
      )

      check = report.to_h[:checks].first

      expect(check[:within_tolerance]).to be false
      expect(check[:results].map { |result| result[:body] })
        .to eq(["mercury_barycenter"])
      expect(check[:error]).to eq(
        "target 7: Errno::ENOENT: No such file or directory - de421_7.csv\n" \
        "target 8: Ephem::Error: boom"
      )
    end
  end

  describe "#passed?" do
    it "is true when every check is within tolerance once finished" do
      report = described_class.new
      report.add_jplephem("de405", [comparison(body: 1, unit: "km/d")])

      expect(report.passed?).to be false

      report.finish

      expect(report.passed?).to be true
    end

    it "is false when a check raised" do
      report = described_class.new
      report.add_jplephem("de405", [comparison(body: 1, unit: "km/d")])
      report.add_testpo_error("inpop21a", Ephem::Error.new("boom"))
      report.finish

      expect(report.passed?).to be false
    end

    it "is false when a check has no results" do
      report = described_class.new
      report.add_jplephem("de405", [])
      report.finish

      expect(report.passed?).to be false
    end
  end

  describe "#write" do
    it "writes an infinite difference as null" do
      report = described_class.new
      report.add_jplephem(
        "de405",
        [comparison(body: 1, unit: "km/d", values: [Float::INFINITY])]
      )

      Dir.mktmpdir do |directory|
        path = report.write(File.join(directory, "accuracy", "report.json"))

        data = JSON.parse(File.read(path))
        velocity = data["checks"].first["results"].first["quantities"]["velocity"]
        expect(velocity["max"]).to be_nil
      end
    end

    it "writes the report as JSON" do
      report = described_class.new
      report.add_jplephem("de405", [comparison(body: 1, unit: "km/d")])

      Dir.mktmpdir do |directory|
        path = report.write(File.join(directory, "accuracy", "report.json"))

        data = JSON.parse(File.read(path))
        expect(data["checks"].first["name"]).to eq("jplephem_de405")
      end
    end
  end

  def comparison(body:, unit:, values: [1.23456789e-10, 1.23456789e-10])
    statistics = Ephem::Tasks::Comparison::Statistics.from(values)
    Ephem::Tasks::Comparison.new([
      Ephem::Tasks::Comparison::Result.new(
        body: body,
        count: 2,
        quantities: {
          velocity: Ephem::Tasks::Comparison::Quantity.new(
            unit: unit,
            statistics: statistics,
            tolerance: 2e-9
          )
        }
      )
    ])
  end
end
