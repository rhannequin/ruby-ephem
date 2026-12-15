# Changelog

## [0.6.1] - 2026-12-15

### Improvements

- `rake validate_accuracy:all` writes `tmp/accuracy/report.json`, with the
  largest, root mean square and 99th percentile differences from jplephem
  for each kernel and target, and from the INPOP21a `testpo` file for each
  body. The Validate accuracy workflow attaches it to each GitHub release as
  `accuracy-report.json`, and https://accuracy.siderealcode.net/ephem/
  shows it. Positions and velocities do not change ([#147])

[#147]: https://github.com/rhannequin/ruby-ephem/pull/147

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.6.0...v0.6.1

## [0.6.0] - 2026-11-30

### Breaking changes

- Remove `Ephem::IO::DAF#map_array`, an alias of `#read_array` kept from
  jplephem. Call `#read_array` instead ([#106], [#115])
- `Ephem::OutOfRangeError` now inherits from `Ephem::Error`, so `rescue
  Ephem::Error` catches it ([#94], [#120])
- `SPK.open` and `PCK.open` raise `Ephem::FileFormatError` instead of
  `ArgumentError` when given the wrong kind of kernel, and no longer turn
  `Errno::EACCES` into `ArgumentError` ([#94], [#120])
- Unsupported SPK segment types and position queries on orientation segments
  raise `Ephem::UnsupportedError` instead of `NotImplementedError` ([#94],
  [#120])
- Remove `Ephem::IndexError`. `Vector#[]` and `Orientation#[]` raise Ruby's
  `IndexError` ([#94], [#120])
- `Ephem::OutOfRangeError#out_of_range_times` is always an Array of every
  uncovered time, as Julian Dates. It used to be a single number, in seconds
  since J2000 or in Julian Date depending on the source ([#127], [#128])
- More errors inherit from `Ephem::Error` ([#129], [#138]):
  - `position_at` and `state_at` on PCK segments and groups raise
    `Ephem::UnsupportedError` instead of `NoMethodError`
  - Reading from a kernel or one of its segments after `close` raises the new
    `Ephem::ClosedKernelError` instead of `IOError`
  - `Ephem::Download` wraps network, TLS and archive errors in
    `Ephem::DownloadError`, keeping the original error as `cause`
- `Ephem::Download` no longer accepts `de431.bsp`, which JPL has removed and
  now answers with a 404. Use `de431t.bsp` instead ([#131], [#135])
- Unsupported SPK data types in `Segment` raise `Ephem::UnsupportedError`
  instead of a `RuntimeError` ([#106], [#115])
- `State` instances are frozen ([#108], [#121])
- `Vector#eql?` and `Orientation#eql?` compare components strictly, consistent
  with `hash`, so `Vector[1, 2, 3].eql?(Vector[1.0, 2.0, 3.0])` is now false
  ([#99], [#123])
- `Excerpt` raises errors instead of printing them and skipping the segment, and
  raises `Ephem::UnsupportedError` for segment types it cannot excerpt ([#98],
  [#113])
- `ruby-ephem excerpt` converts dates to the Julian Date at midnight instead of
  noon, so an excerpt starts and ends 12 hours earlier than before ([#95],
  [#114])
- `require "ephem"` no longer loads `net/http`, `optparse`, `date`, `tempfile`
  or `zlib`. Code that used them without requiring them must now require them
  itself ([#105], [#119])
- Remove unused code: `ChebyshevPolynomial.evaluate_derivative` (use
  `.evaluate_with_derivative`), `SPK::TYPES` (`SPK::INPOP` and `SPK::JPL_DE`
  remain), the `IO::RecordData` readers for the backward and free record
  pointers, format, FTP string and reserved areas, and the
  `Excerpt::DAFWriter` readers other than `summary_format` ([#142])
- Rename `Excerpt::DAFWriter#fward=` and `#bward=` to `#forward_record=` and
  `#backward_record=`, and the `:n_summaries` key returned by
  `IO::RecordParser#parse_summary_control` to `:summary_count` ([#142])

### Deprecations

- `Ephem::SPK::TYPES` is deprecated. Compare `SPK#type` with `SPK::INPOP` or
  `SPK::JPL_DE` instead ([#144])

### Features

- Add `Vector#*` and `Vector#/` with a scalar and unary `Vector#-@`, and give
  `State` `==`, `eql?` and `hash` ([#108], [#121])
- `SPK.open` and `PCK.open` take a block, like `File.open`: the kernel is closed
  when the block returns or raises, and the block's value is returned ([#100],
  [#116])
- Add `SPK#position_at` and `SPK#state_at` to get the position or state of any
  target relative to any center, chaining the stored pairs that link them
  ([#107], [#112])
- `Download` fetches the lunar orientation kernel (`inpop21a.bpc`) and the
  TT-TDB time ephemeris (`inpop21a_time.bsp`) that IMCCE ships with each INPOP
  kernel. Segments of the time ephemeris are described as "Time Center" ->
  "TT-TDB" ([#134])
- `Ephem::Download` can download `de431t.bsp`, `de442.bsp` and `de442t.bsp`
  from JPL ([#131], [#135])

### Improvements

- Fix documentation errors: broken README links, an undefined variable in the
  rotation example, wrong constant names in YARD examples, and the J2000 epoch
  and accuracy wording ([#106], [#115])
- Document how to enable YJIT, which makes computations about 2 to 2.5 times
  faster ([#104], [#110])
- Ship only runtime files in the gem and require MFA to publish it. The
  `validate_accuracy` rake task is defined in `rakelib/`, and its code under
  `lib/ephem/tasks/` is left out of the gem ([#109], [#124])
- Load `Ephem::CLI`, `Ephem::Download` and `Ephem::Excerpt` on first use, so
  `require "ephem"` no longer loads `net/http`, `optparse`, `date`, `tempfile`
  or `zlib` ([#105], [#119])
- Out-of-range errors name the requested Julian Date and calendar date, the pair
  or body, and the range it covers, instead of a time in seconds since J2000
  ([#127], [#128])
- Validate INPOP21a against the IMCCE `testpo` file with
  `rake validate_accuracy:testpo`, also run by `validate_accuracy:all` in CI
  ([#143])
- Add a `CITATION.cff`, so GitHub shows how to cite ruby-ephem and Zenodo
  can archive releases ([#145])

### Bug fixes

- Show body names as written, so segment descriptions say "Earth-Moon
  Barycenter" instead of "Earth-moon Barycenter" ([#101], [#126])
- Read DAF summary integers as signed, so segments with a negative NAIF ID
  (spacecraft, some small bodies) can be looked up and excerpted ([#93], [#117])
- Raise `Ephem::FileFormatError` when a kernel file is truncated, instead of
  failing later with an unrelated `NoMethodError` ([#103], [#122])
- Fix a race in the cached interval lookup that could return a wrong position
  when the same segment is queried from several threads ([#97], [#125])
- Raise `Ephem::FileFormatError` instead of looping forever when the summary
  record chain of a malformed kernel points back to an earlier record ([#102],
  [#118])
- Evaluate the velocity of SPK type 3 segments from their stored velocity
  coefficients, as SPICE does, instead of differentiating the position ([#96],
  [#111])
- `Vector#==` and `Orientation#==` return false for objects of another class,
  including `nil`, instead of raising `Ephem::InvalidInputError` ([#99], [#123])
- `Excerpt` writes the excerpt to a temporary file and renames it into place,
  so a failure leaves no partial file ([#98], [#113])
- `ruby-ephem` writes errors to stderr and exits with status 1 when a command
  fails, and rejects invalid `--targets` values instead of reading them as `0`
  ([#95], [#114])
- `Vector#/` always returns Float components, so `Vector[1, 2, 3] / 2` is
  `Vector[0.5, 1.0, 1.5]` instead of `Vector[0, 1, 1]`. Dividing by `0` gives
  Infinity or NaN components instead of raising `ZeroDivisionError` ([#130],
  [#136])
- Raise `Ephem::FileFormatError` naming the missing record when a kernel is
  empty or ends inside one of its file, comment, summary or name records,
  instead of an `IOError` or a record silently padded with null bytes.
  `SPK.open`, `PCK.open` and the `ruby-ephem` command also close the file when
  the kernel cannot be read ([#133], [#137])
- Fix a race where clearing a segment's data, or closing its kernel, while
  another thread queries it raised `NoMethodError` ([#132], [#139])

[#93]: https://github.com/rhannequin/ruby-ephem/issues/93
[#94]: https://github.com/rhannequin/ruby-ephem/issues/94
[#95]: https://github.com/rhannequin/ruby-ephem/issues/95
[#96]: https://github.com/rhannequin/ruby-ephem/issues/96
[#97]: https://github.com/rhannequin/ruby-ephem/issues/97
[#98]: https://github.com/rhannequin/ruby-ephem/issues/98
[#99]: https://github.com/rhannequin/ruby-ephem/issues/99
[#100]: https://github.com/rhannequin/ruby-ephem/issues/100
[#101]: https://github.com/rhannequin/ruby-ephem/issues/101
[#102]: https://github.com/rhannequin/ruby-ephem/issues/102
[#103]: https://github.com/rhannequin/ruby-ephem/issues/103
[#104]: https://github.com/rhannequin/ruby-ephem/issues/104
[#105]: https://github.com/rhannequin/ruby-ephem/issues/105
[#106]: https://github.com/rhannequin/ruby-ephem/issues/106
[#107]: https://github.com/rhannequin/ruby-ephem/issues/107
[#108]: https://github.com/rhannequin/ruby-ephem/issues/108
[#109]: https://github.com/rhannequin/ruby-ephem/issues/109
[#110]: https://github.com/rhannequin/ruby-ephem/pull/110
[#111]: https://github.com/rhannequin/ruby-ephem/pull/111
[#112]: https://github.com/rhannequin/ruby-ephem/pull/112
[#113]: https://github.com/rhannequin/ruby-ephem/pull/113
[#114]: https://github.com/rhannequin/ruby-ephem/pull/114
[#115]: https://github.com/rhannequin/ruby-ephem/pull/115
[#116]: https://github.com/rhannequin/ruby-ephem/pull/116
[#117]: https://github.com/rhannequin/ruby-ephem/pull/117
[#118]: https://github.com/rhannequin/ruby-ephem/pull/118
[#119]: https://github.com/rhannequin/ruby-ephem/pull/119
[#120]: https://github.com/rhannequin/ruby-ephem/pull/120
[#121]: https://github.com/rhannequin/ruby-ephem/pull/121
[#122]: https://github.com/rhannequin/ruby-ephem/pull/122
[#123]: https://github.com/rhannequin/ruby-ephem/pull/123
[#124]: https://github.com/rhannequin/ruby-ephem/pull/124
[#125]: https://github.com/rhannequin/ruby-ephem/pull/125
[#126]: https://github.com/rhannequin/ruby-ephem/pull/126
[#127]: https://github.com/rhannequin/ruby-ephem/issues/127
[#128]: https://github.com/rhannequin/ruby-ephem/pull/128
[#129]: https://github.com/rhannequin/ruby-ephem/issues/129
[#130]: https://github.com/rhannequin/ruby-ephem/issues/130
[#131]: https://github.com/rhannequin/ruby-ephem/issues/131
[#132]: https://github.com/rhannequin/ruby-ephem/issues/132
[#133]: https://github.com/rhannequin/ruby-ephem/issues/133
[#134]: https://github.com/rhannequin/ruby-ephem/pull/134
[#135]: https://github.com/rhannequin/ruby-ephem/pull/135
[#136]: https://github.com/rhannequin/ruby-ephem/pull/136
[#137]: https://github.com/rhannequin/ruby-ephem/pull/137
[#138]: https://github.com/rhannequin/ruby-ephem/pull/138
[#139]: https://github.com/rhannequin/ruby-ephem/pull/139
[#142]: https://github.com/rhannequin/ruby-ephem/pull/142
[#143]: https://github.com/rhannequin/ruby-ephem/pull/143
[#144]: https://github.com/rhannequin/ruby-ephem/pull/144
[#145]: https://github.com/rhannequin/ruby-ephem/pull/145

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.5.2...v0.6.0

## [0.5.2] - 2026-11-24

### Bug fixes

- `Ephem::Download` no longer fails on IMCCE kernels when
  `Encoding.default_internal` is set, as it is in Rails apps ([#91], [#92])

[#91]: https://github.com/rhannequin/ruby-ephem/issues/91
[#92]: https://github.com/rhannequin/ruby-ephem/pull/92

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.5.1...v0.5.2

## [0.5.1] - 2026-11-24

### Improvements

- Replace the `minitar` dependency with RubyGems' built-in tar reader, which
  clears the GHSA-r6vf-943r-2wvw advisory reported by `bundle audit` while
  keeping Ruby 3.0 support ([#88])
- Copy IMCCE kernels out of their archive in chunks instead of reading them
  into memory whole ([#89])
- Pin CI runners to Ubuntu 24.04 ([#86])

### Bug fixes

- `Ephem::Download` raises `Ephem::DownloadError` on HTTP errors instead of
  saving the error page as the kernel ([#87], [#89])
- `Ephem::Download` raises `Ephem::DownloadError` when an IMCCE archive does
  not contain the requested kernel, instead of returning without writing a
  file ([#87], [#89])
- A failed or interrupted download no longer leaves a partial file behind or
  removes an existing kernel at the target path ([#89])

[#86]: https://github.com/rhannequin/ruby-ephem/pull/86
[#87]: https://github.com/rhannequin/ruby-ephem/issues/87
[#88]: https://github.com/rhannequin/ruby-ephem/pull/88
[#89]: https://github.com/rhannequin/ruby-ephem/pull/89

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.5.0...v0.5.1

## [0.5.0] - 2026-06-23

### Features

- Read binary PCK (`DAF/PCK`) orientation kernels via `Ephem::PCK`, exposing a
  body's Euler angles and rates over time (`angles_at`, `orientation_at`), the
  foundation for DE440-grade lunar libration ([#76], [#80])
- Add `Ephem::Core::Orientation` (Euler angles + optional rates) and
  `Ephem::Core::Rotation` (kernel-agnostic rotation-matrix helpers), plus
  `Orientation#to_matrix` / `OrientationSegment#matrix_at` for the built-in
  3-1-3 (Z-X-Z) reference→body convention
- Excerpt and the `excerpt` CLI now support binary PCK kernels, detecting the
  kernel kind automatically
- Download binary PCK lunar orientation kernels from NAIF via `Ephem::Download`
- Add `#inspect` and `#to_s` to `State` for easier debugging ([#67])

### Improvements

- Route queries to the covering segment when a body/pair spans multiple
  time-split segments (SPK and PCK), with no overhead for single-segment keys
- Share the type-2 Chebyshev machinery between SPK and PCK segments
- Evaluate position and velocity in a single Chebyshev pass
  (`ChebyshevPolynomial.evaluate_with_derivative`), speeding up every state /
  orientation query (`compute_and_differentiate`, `state_at`, `orientation_at`)
  with bit-for-bit identical results
- Correct the documented velocity unit to km/day (the actual, validated value)
- Remove the `numo-narray` dependency ([#65])
- Skip derivative evaluation in `Segment#compute` ([#57])
- Hoist loop-invariant `t2` computation in Chebyshev evaluation ([#58])
- Cache the `RecordParser` instance in `SummaryManager` ([#63])
- Eliminate a redundant `read_record` call in `SummaryManager` ([#62])
- Replace duplicated endianness format lookups with shared constants ([#64])
- Replace `instance_variable_get` with proper `attr_reader`s in `Excerpt`
  ([#66])
- Use separate error margins for position and velocity validation ([#61])
- Add a comprehensive benchmark suite ([#68])
- Upgrade default Ruby to 4.0.5 ([#81])
- Match SPICE last-loaded-wins precedence for overlapping segments ([#83])
- Add a dedicated spec for the shared type-2 Chebyshev evaluation ([#84])
- Bump standard from 1.50.0 to 1.55.0 by @dependabot ([#45], [#46], [#56],
  [#78])
- Bump actions/checkout from 4 to 7 by @dependabot ([#44], [#52], [#79])
- Bump rake from 13.3.0 to 13.4.2 by @dependabot ([#48], [#73])
- Bump zlib from 3.2.1 to 3.2.3 by @dependabot ([#49], [#70])
- Bump rspec from 3.13.1 to 3.13.2 by @dependabot ([#47])
- Bump parallel from 1.27.0 to 1.28.0 by @dependabot ([#71])
- Bump benchmark-ips from 2.14.0 to 2.15.1 by @dependabot ([#75])
- Bump json from 2.18.1 to 2.19.2 by @dependabot ([#77])

### Bug fixes

- Fix `compute_and_differentiate` returning mismatched velocities for an array
  of times
- Fix precision loss in `time_to_seconds` for dates far from J2000 ([#60])

[#44]: https://github.com/rhannequin/ruby-ephem/pull/44
[#45]: https://github.com/rhannequin/ruby-ephem/pull/45
[#46]: https://github.com/rhannequin/ruby-ephem/pull/46
[#47]: https://github.com/rhannequin/ruby-ephem/pull/47
[#48]: https://github.com/rhannequin/ruby-ephem/pull/48
[#49]: https://github.com/rhannequin/ruby-ephem/pull/49
[#52]: https://github.com/rhannequin/ruby-ephem/pull/52
[#56]: https://github.com/rhannequin/ruby-ephem/pull/56
[#57]: https://github.com/rhannequin/ruby-ephem/pull/57
[#58]: https://github.com/rhannequin/ruby-ephem/pull/58
[#60]: https://github.com/rhannequin/ruby-ephem/pull/60
[#61]: https://github.com/rhannequin/ruby-ephem/pull/61
[#62]: https://github.com/rhannequin/ruby-ephem/pull/62
[#63]: https://github.com/rhannequin/ruby-ephem/pull/63
[#64]: https://github.com/rhannequin/ruby-ephem/pull/64
[#65]: https://github.com/rhannequin/ruby-ephem/pull/65
[#66]: https://github.com/rhannequin/ruby-ephem/pull/66
[#67]: https://github.com/rhannequin/ruby-ephem/pull/67
[#68]: https://github.com/rhannequin/ruby-ephem/pull/68
[#70]: https://github.com/rhannequin/ruby-ephem/pull/70
[#71]: https://github.com/rhannequin/ruby-ephem/pull/71
[#73]: https://github.com/rhannequin/ruby-ephem/pull/73
[#75]: https://github.com/rhannequin/ruby-ephem/pull/75
[#76]: https://github.com/rhannequin/ruby-ephem/issues/76
[#77]: https://github.com/rhannequin/ruby-ephem/pull/77
[#78]: https://github.com/rhannequin/ruby-ephem/pull/78
[#79]: https://github.com/rhannequin/ruby-ephem/pull/79
[#80]: https://github.com/rhannequin/ruby-ephem/pull/80
[#81]: https://github.com/rhannequin/ruby-ephem/pull/81
[#83]: https://github.com/rhannequin/ruby-ephem/pull/83
[#84]: https://github.com/rhannequin/ruby-ephem/pull/84

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.4.1...v0.5.0

## [0.4.1] - 2025-08-03

### Improvements

- Exclude BSP files from release ([#42])

[#42]: https://github.com/rhannequin/ruby-ephem/pull/42

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.4.0...v0.4.1

## [0.4.0] - 2025-06-09

### Improvements

- Improve Chebyshev polynomial performance ([#33])
- Improve download file management ([#34])
- Validate against all kernels and date ranges ([#36])
- Add supported Ruby versions ([#35])
- Bump rspec from 3.13.0 to 3.13.1 by @dependabot ([#38])
- Bump rake from 13.2.1 to 13.3.0 by @dependabot ([#39])
- Bump csv from 3.3.4 to 3.3.5 by @dependabot ([#40])

[#33]: https://github.com/rhannequin/ruby-ephem/pull/33
[#34]: https://github.com/rhannequin/ruby-ephem/pull/34
[#35]: https://github.com/rhannequin/ruby-ephem/pull/35
[#36]: https://github.com/rhannequin/ruby-ephem/pull/36
[#38]: https://github.com/rhannequin/ruby-ephem/pull/38
[#39]: https://github.com/rhannequin/ruby-ephem/pull/39
[#40]: https://github.com/rhannequin/ruby-ephem/pull/40

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.3.1...v0.4.0

## [0.3.1] - 2025-05-16

### Bug fixes

- Write downloaded ephemeris in binary mode by @trevorturk ([#31])

### Improvements

- Bump standard from 1.49.0 to 1.50.0 by @dependabot ([#29])

### New Contributors

- @trevorturk made their first contribution in [#31]

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.3.0...v0.3.1

[#29]: https://github.com/rhannequin/ruby-ephem/pull/29
[#31]: https://github.com/rhannequin/ruby-ephem/pull/31

## [0.3.0] - 2025-04-30

## Features

- Improve find_interval with binary search ([#24])
- Use alias methods to get segment position or state ([#27])

## Improvements

- Bump irb from 1.15.1 to 1.15.2 by @dependabot ([#21])
- Bump standard from 1.47.0 to 1.49.0 by @dependabot ([#23])
- Bump csv from 3.3.3 to 3.3.4 by @dependabot ([#25])
- Bump parallel from 1.26.3 to 1.27.0 by @dependabot ([#26])

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.2.0...v0.3.0

[#21]: https://github.com/rhannequin/ruby-ephem/pull/21
[#23]: https://github.com/rhannequin/ruby-ephem/pull/23
[#24]: https://github.com/rhannequin/ruby-ephem/pull/24
[#25]: https://github.com/rhannequin/ruby-ephem/pull/25
[#26]: https://github.com/rhannequin/ruby-ephem/pull/26
[#27]: https://github.com/rhannequin/ruby-ephem/pull/27

## [0.2.0] - 2025-03-28

### Features

- Simplify download ([#12])
- SPK excerpt generator ([#13])
- Improve documentation on excerpts ([#16])
- IMCCE INPOP support ([#20])

### Improvements

- Add Dependabot ([#6])
- Replace testing kernel ([#17])
- Add `irb` to dev dependencies ([#14])
- Add support for Rubies `3.2.7` and `3.4.2` ([#15])
- Bump csv from 3.3.0 to 3.3.2 by @dependabot ([#7])
- Bump standard from 1.43.0 to 1.44.0 by @dependabot ([#8])
- Bump standard from 1.44.0 to 1.45.0 by @dependabot ([#9])
- Bump csv from 3.3.2 to 3.3.3 by @dependabot ([#11])
- Bump standard from 1.45.0 to 1.47.0 by @dependabot ([#10])
- Bump json from 2.10.1 to 2.10.2 by @dependabot ([#18])

### New Contributors

- @dependabot made their first contribution in [#7]

**Full Changelog**: https://github.com/rhannequin/ruby-ephem/compare/v0.1.0...v0.2.0

[#6]: https://github.com/rhannequin/ruby-ephem/pull/6
[#7]: https://github.com/rhannequin/ruby-ephem/pull/7
[#8]: https://github.com/rhannequin/ruby-ephem/pull/8
[#9]: https://github.com/rhannequin/ruby-ephem/pull/9
[#10]: https://github.com/rhannequin/ruby-ephem/pull/10
[#11]: https://github.com/rhannequin/ruby-ephem/pull/11
[#12]: https://github.com/rhannequin/ruby-ephem/pull/12
[#13]: https://github.com/rhannequin/ruby-ephem/pull/13
[#14]: https://github.com/rhannequin/ruby-ephem/pull/14
[#15]: https://github.com/rhannequin/ruby-ephem/pull/15
[#16]: https://github.com/rhannequin/ruby-ephem/pull/16
[#17]: https://github.com/rhannequin/ruby-ephem/pull/17
[#18]: https://github.com/rhannequin/ruby-ephem/pull/18
[#20]: https://github.com/rhannequin/ruby-ephem/pull/20

## [0.1.0] - 2025-01-01

- Initial release
