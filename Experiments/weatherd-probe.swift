import Darwin
import Foundation
import ObjectiveC.runtime
import XPC

private struct ServiceResult: Encodable {
    let service: String
    let reply: String
}

private struct RuntimeResult: Encodable {
    let loaded: Bool
    let protocols: [String]
    let classes: [String: [String]]
}

private let framework = "/System/Library/PrivateFrameworks/WeatherDaemon.framework/WeatherDaemon"
private let services = [
    "com.apple.weatherd.weatherkit",
    "com.apple.weatherd.database",
    "com.apple.weatherd.summary-strings",
    "com.apple.weatherd.predicted-locations",
]

private func handshake(_ service: String) -> ServiceResult {
    let queue = DispatchQueue(label: "weatherd-probe.\(service)")
    let connection = xpc_connection_create_mach_service(service, queue, 0)
    xpc_connection_set_event_handler(connection) { _ in }
    xpc_connection_resume(connection)
    let completion = DispatchSemaphore(value: 0)
    var description = "timeout"
    xpc_connection_send_message_with_reply(
        connection,
        xpc_dictionary_create(nil, nil, 0),
        queue
    ) { reply in
        description = String(cString: xpc_copy_description(reply))
        completion.signal()
    }
    _ = completion.wait(timeout: .now() + 1)
    xpc_connection_cancel(connection)
    return ServiceResult(service: service, reply: description)
}

private func runtime() -> RuntimeResult {
    let loaded = dlopen(framework, RTLD_NOW) != nil
    let protocolNames = [
        "WeatherDaemon.DaemonServiceType",
        "WeatherDaemon.WDSJWTAuthenticatorServiceListenerType",
        "WeatherDaemon.WeatherDataServiceProxyType",
    ].filter { NSProtocolFromString($0) != nil }
    let classNames = [
        "WeatherDaemon.WeatherDataProxyRequest",
        "WeatherDaemon.WeatherDataProxyResponse",
        "WeatherDaemon.WeatherDataServiceProxy",
    ]
    var classes: [String: [String]] = [:]
    for name in classNames {
        guard let type = NSClassFromString(name) else { continue }
        var count: UInt32 = 0
        guard let methods = class_copyMethodList(type, &count) else { continue }
        defer { free(methods) }
        classes[name] = (0..<Int(count)).map {
            String(cString: sel_getName(method_getName(methods[$0])))
        }.sorted()
    }
    return RuntimeResult(loaded: loaded, protocols: protocolNames, classes: classes)
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
if CommandLine.arguments.dropFirst().first == "runtime" {
    print(String(decoding: try encoder.encode(runtime()), as: UTF8.self))
} else {
    print(String(decoding: try encoder.encode(services.map(handshake)), as: UTF8.self))
}
