import Foundation
import CoreBluetooth
import IOBluetooth

/// Joins a Bluetooth device this Mac already knows, or lets it go. macOS asks for the permission the first time it is really used, never before.
public enum GadgetLink {
    public enum Answer: Sendable, Equatable { case done, forbidden, failed }

    public static func set(_ address: String, on: Bool) async -> Answer {
        // Without this line in the property list macOS ends the program that asks.
        guard Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil else { return .forbidden }
        if [.denied, .restricted].contains(CBManager.authorization) { return .forbidden }
        // The device answers when it likes, and the call waits for it.
        return await withCheckedContinuation { c in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let device = IOBluetoothDevice(addressString: address), device.isPaired() else { c.resume(returning: CBManager.authorization == .denied ? .forbidden : .failed); return }
                if device.isConnected() == on { c.resume(returning: .done); return }
                let code = on ? device.openConnection() : device.closeConnection()
                for _ in 0..<20 where device.isConnected() != on { usleep(150_000) }
                c.resume(returning: device.isConnected() == on ? .done : code == kIOReturnNotPermitted ? .forbidden : .failed)
            }
        }
    }
}
