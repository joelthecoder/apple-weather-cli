import Testing

@testable import WeatherCore

@Suite("Shortcut payload parsing")
struct PayloadParserTests {
    @Test("Parses the versioned wire format")
    func parsesPayload() throws {
        let report = try PayloadParser().parse(
            """
            schema=1
            location=Rainford, Ontario
            condition=Mostly Cloudy
            temperature=18°C
            feelsLike=17°C
            high=21°C
            low=11°C
            humidity=54%
            precipitationChance=20%
            windSpeed=13 km/h
            uvIndex=3
            """
        )

        #expect(report.location == "Rainford, Ontario")
        #expect(report.condition == "Mostly Cloudy")
        #expect(report.temperature == "18°C")
        #expect(report.precipitationChance == "20%")
        #expect(report.source == "Apple Weather")
    }

    @Test("Values may contain equals signs")
    func preservesEqualsSigns() throws {
        let report = try PayloadParser().parse(
            "schema=1\nlocation=A=B\ncondition=Clear\ntemperature=20°C"
        )
        #expect(report.location == "A=B")
    }

    @Test("Preserves multiline addresses from Shortcuts")
    func preservesMultilineAddress() throws {
        let report = try PayloadParser().parse(
            "schema=1\nlocation=16 Example Street\nSunmere ON\ncondition=Cloudy\ntemperature=17°C"
        )

        #expect(report.location == "16 Example Street\nSunmere ON")
    }

    @Test("Rejects empty output")
    func rejectsEmptyPayload() {
        #expect(throws: PayloadParser.ParseError.emptyPayload) {
            try PayloadParser().parse(" \n")
        }
    }

    @Test("Rejects incompatible shortcut versions")
    func rejectsUnknownSchema() {
        #expect(throws: PayloadParser.ParseError.unsupportedSchema("99")) {
            try PayloadParser().parse(
                "schema=99\nlocation=Rainford\ncondition=Clear\ntemperature=20°C"
            )
        }
    }

    @Test("Requires core fields", arguments: ["location", "condition", "temperature"])
    func requiresCoreField(field: String) {
        var values = [
            "schema": "1", "location": "Rainford", "condition": "Clear", "temperature": "20°C",
        ]
        values.removeValue(forKey: field)
        let payload = values.map { "\($0.key)=\($0.value)" }.joined(separator: "\n")

        #expect(throws: PayloadParser.ParseError.missingField(field)) {
            try PayloadParser().parse(payload)
        }
    }
}
