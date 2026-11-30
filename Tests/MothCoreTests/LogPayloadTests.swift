import Foundation
import Testing
@testable import MothCore

/// Test payment model for an open payload
private struct StubPayment: LogPayload {
    /// Payload kind
    static let kind = "payment"

    /// Payment amount
    var amount: Int

    /// Payer phone
    var phone: String

    /// Payment method
    var method: String = "card"
}

struct LogPayloadTests {
    /// Payment with a phone that gets masked
    private let payment = StubPayment(amount: Constants.amount, phone: Constants.phone)

    // MARK: - Encoding

    @Test("Payload round-trips through decoded")
    func payloadRoundTripsThroughDecoded() {
        let decoded = AnyLogPayload(self.payment).decoded(as: StubPayment.self)

        #expect(decoded == self.payment)
    }

    @Test("Decoding with another kind returns nil")
    func decodedWithOtherKindIsNil() {
        let decoded = AnyLogPayload(self.payment).decoded(as: NetworkRecord.self)

        #expect(decoded == nil)
    }

    @Test("Entry with payload encodes to the payload fixture")
    func entryWithPayloadEncodesToFixture() throws {
        var entry = Fixtures.fixedEntry
        entry.payload = AnyLogPayload(
            StubPayment(amount: Constants.amount, phone: Constants.phone, method: Constants.method)
        )

        let encoded = try JSONEncoder.moth().encode(entry)
        let expected = try Fixtures.data(Constants.payloadFixture)

        #expect(try JSONDecoder().decode(LogValue.self, from: encoded)
            == JSONDecoder().decode(LogValue.self, from: expected))
    }

    // MARK: - JSON

    @Test("JSON value is a payload of kind json and round-trips")
    func jsonValueIsPayload() {
        let json = LogValue.object(["aps": .object(["alert": .string("Hi")])])
        let payload = AnyLogPayload(json)

        #expect(payload.kind == "json")
        #expect(payload.value == json)
        #expect(payload.decoded(as: LogValue.self) == json)
    }

    @Test("Keys inside a JSON value payload are masked")
    func jsonValuePayloadIsMasked() {
        var entry = Fixtures.entry()
        entry.payload = AnyLogPayload(
            LogValue.object(["user": .object(["phone": .string(Constants.phone)])])
        )

        let masked = LogMasker(masking: Moth.Masking(keys: ["phone"])).mask(entry)
        let value = masked.payload?.decoded(as: LogValue.self)

        #expect(value != nil)
        #expect(value != entry.payload?.decoded(as: LogValue.self))
    }

    // MARK: - String

    @Test("String with a JSON object is stored as a JSON tree")
    func jsonStringIsTree() {
        let payload = AnyLogPayload(#"{"id":"7","items":[1]}"#)

        #expect(payload.kind == LogValue.kind)
        #expect(payload.value == LogValue.object([
            "id": LogValue.string("7"),
            "items": LogValue.array([LogValue.int(1)]),
        ]))
    }

    @Test(
        "String without JSON or with a JSON scalar stays text",
        arguments: ["plain", "42", "null", #""x""#, ""]
    )
    func nonJSONStringIsText(text: String) {
        let payload = AnyLogPayload(text)

        #expect(payload.kind == String.kind)
        #expect(payload.value == LogValue.string(text))
    }

    @Test("Nested key inside a JSON string payload is masked")
    func jsonStringPayloadIsMasked() {
        var entry = Fixtures.entry()
        entry.payload = AnyLogPayload(#"{"user":{"phone":"\#(Constants.phone)"}}"#)

        let masked = LogMasker(masking: Moth.Masking(keys: [Constants.phoneKey])).mask(entry)

        #expect(masked.payload?.value == LogValue.object([
            "user": LogValue.object([
                Constants.phoneKey: LogValue.string(Constants.maskedPhone),
            ]),
        ]))
    }

    @Test("Unknown payload kind stays readable")
    func unknownKindStaysReadable() throws {
        let json = try Fixtures.text(Constants.payloadFixture)
            .replacingOccurrences(of: "\"payment\"", with: "\"chat\"")

        let entry = try JSONDecoder.moth().decode(LogEntry.self, from: Data(json.utf8))

        #expect(entry.payload?.kind == "chat")
        #expect(entry.payload?.value == .object([
            "amount": .int(Int64(Constants.amount)),
            "method": .string(Constants.method),
            "phone": .string(Constants.phone)
        ]))
    }

    @Test("JSON value keeps large integers exact")
    func jsonValueKeepsIntegersExact() throws {
        let value = LogValue.int(Constants.largeInteger)

        let data = try JSONEncoder.moth().encode(value)
        let decoded = try JSONDecoder.moth().decode(LogValue.self, from: data)

        #expect(decoded == value)
    }

    // MARK: - Search and masking

    @Test("Search finds a string leaf of the payload")
    func searchFindsPayloadStringLeaf() {
        let payload = AnyLogPayload(StubPayment(amount: 1, phone: "1", method: Constants.method))
        let entry = Fixtures.entry(payload: payload)

        #expect(LogQuery(text: Constants.method).matches(entry))
        #expect(LogQuery(text: "amount").matches(entry) == false)
    }

    @Test("Payload value under a masked key is masked")
    func payloadValueByKeyIsMasked() {
        let masker = LogMasker(masking: Moth.Masking(keys: [Constants.phoneKey]))

        let masked = masker.mask(Fixtures.entry(payload: AnyLogPayload(self.payment)))

        guard case let .object(object) = masked.payload?.value else {
            Issue.record("Payload is not an object")
            return
        }

        #expect(object[Constants.phoneKey] == .string(Constants.maskedPhone))
        #expect(object["amount"] == .int(Int64(Constants.amount)))
        #expect(masker.mask(masked) == masked)
    }

    @Test("Network entry exposes the typed record")
    func networkEntryExposesTypedRecord() {
        let record = Fixtures.network(url: "\(Fixtures.Constants.baseURLString)x", body: "b")

        let entry = Fixtures.entry(network: record)

        #expect(entry.network == record)
    }

    @Test("Network payload survives masking with keys equal to its field names")
    func networkPayloadSurvivesMaskingWithFieldNameKeys() {
        let masker = LogMasker(masking: Moth.Masking(keys: ["code", "url", "headers", "body"]))
        let failure = NetworkRecord.Failure(
            domain: "NSURLErrorDomain",
            code: Constants.failureCode,
            message: "offline"
        )
        let record = Fixtures.network(statusCode: nil, failure: failure)

        let masked = masker.mask(Fixtures.entry(network: record))

        #expect(masked.network != nil)
        #expect(masked.network?.failure?.code == Constants.failureCode)
        #expect(masker.mask(masked) == masked)
    }

    @Test("Undecodable network kind falls back to the generic pass")
    func undecodableNetworkKindFallsBackToGenericPass() {
        let masker = LogMasker(masking: Moth.Masking(keys: [Constants.phoneKey]))
        let payload = AnyLogPayload(
            kind: "network",
            value: .object([Constants.phoneKey: .string(Constants.phone)])
        )

        let masked = masker.mask(Fixtures.entry(payload: payload))

        let expected = LogValue.object([Constants.phoneKey: .string(Constants.maskedPhone)])
        #expect(masked.payload?.value == expected)
    }
}

// MARK: - Constants

private extension LogPayloadTests {
    enum Constants {
        /// File with a payload entry in the first format version
        static let payloadFixture = "entry-payload-v1.json"

        /// Test payment amount
        static let amount = 990

        /// Payment method in the test payment
        static let method = "sbp"

        /// Phone that gets masked
        static let phone = Fixtures.Constants.phone

        /// Phone after masking
        static let maskedPhone = Fixtures.Constants.maskedPhone

        /// Payload key holding the phone
        static let phoneKey = "phone"

        /// Error code for a missing network connection
        static let failureCode = -1009

        /// Integer that loses precision when passed through Double
        static let largeInteger: Int64 = 9_007_199_254_740_993
    }
}
