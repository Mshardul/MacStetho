import Foundation
import MacStethoCore
import Testing

@testable import MacStethoSystem

@Test func madeUpNettopLinesYieldPidAndBytes() {
    let text = """
        time,,bytes_in,bytes_out
        00:00:01,MadeUpApp.4242,1000,200
        00:00:01,OtherHelper.7,50,9

        """
    let samples = NettopParser.samples(from: Data(text.utf8))
    #expect(
        samples == [
            AppTrafficSample(pid: 4_242, receivedBytes: 1_000, sentBytes: 200),
            AppTrafficSample(pid: 7, receivedBytes: 50, sentBytes: 9),
        ])
}

@Test func aNameColumnIsIgnored() {
    let text = """
        time,,bytes_in,bytes_out
        00:00:01,TotallyMadeUpName.99,12,34

        """
    let samples = NettopParser.samples(from: Data(text.utf8))
    #expect(samples == [AppTrafficSample(pid: 99, receivedBytes: 12, sentBytes: 34)])
}

@Test func aCommaInsideQuotesDoesNotMoveTheByteColumns() {
    let text = "time,,bytes_in,bytes_out\n00:00:01,\"Made, Up.5\",70,8\n"
    let samples = NettopParser.samples(from: Data(text.utf8))
    #expect(samples == [AppTrafficSample(pid: 5, receivedBytes: 70, sentBytes: 8)])
}

@Test func aLineThatIsNotUTF8IsSkipped() {
    var data = Data("time,,bytes_in,bytes_out\n00:00:01,Good.1,10,2\n".utf8)
    data.append(contentsOf: [0xFF, 0xFE, 0x0A])
    data.append(contentsOf: Data("00:00:01,Also.2,3,4\n".utf8))
    let samples = NettopParser.samples(from: data)
    #expect(
        samples == [
            AppTrafficSample(pid: 1, receivedBytes: 10, sentBytes: 2),
            AppTrafficSample(pid: 2, receivedBytes: 3, sentBytes: 4),
        ])
}

@Test func textWithoutByteColumnsIsUnparsed() {
    let parsed = NettopParser.parse(Data("time,name,other\n00:00:01,MadeUp.1,2\n".utf8))
    #expect(!parsed.recognisedHeader)
    #expect(parsed.samples.isEmpty)
}
