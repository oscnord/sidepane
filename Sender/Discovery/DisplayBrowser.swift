import dnssd
import Foundation

@MainActor
final class DisplayBrowser {
    var onChange: ([DisplayService]) -> Void = { _ in }

    private var handle: DNSServiceHandle?
    private var lookups: [String: ServiceLookup] = [:]
    private var services: [String: DisplayService] = [:]

    func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        handle = DNSServiceHandle { reference in
            DNSServiceBrowse(reference, 0, 0, DisplayService.type, nil, { _, flags, interface, error, name, _, domain, context in
                if error != kDNSServiceErr_NoError { Log.session.error("can't look for displays: \(error)") }
                guard error == kDNSServiceErr_NoError, isThunderboltBridge(interface: interface),
                      let name = name.map({ String(cString: $0) }), let domain = domain.map({ String(cString: $0) })
                else { return }
                let isAdded = flags & DNSServiceFlags(kDNSServiceFlagsAdd) != 0
                nonisolated(unsafe) let context = context!
                MainActor.assumeIsolated {
                    let browser = Unmanaged<DisplayBrowser>.fromOpaque(context).takeUnretainedValue()
                    isAdded ? browser.add(name, domain: domain, interface: interface) : browser.remove(name)
                }
            }, context)
        }
    }

    private func add(_ name: String, domain: String, interface: UInt32) {
        lookups[name] = ServiceLookup(name: name, domain: domain, interface: interface) { [weak self] service in
            self?.services[name] = service
            self?.publish()
        }
    }

    private func remove(_ name: String) {
        lookups[name] = nil
        services[name] = nil
        publish()
    }

    private func publish() {
        onChange(services.values.sorted { $0.name < $1.name })
    }
}
