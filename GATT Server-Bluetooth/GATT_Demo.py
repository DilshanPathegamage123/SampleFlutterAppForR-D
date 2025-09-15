
import json
import objc
from Foundation import NSObject, NSData
from PyObjCTools import AppHelper
from CoreBluetooth import (
    CBPeripheralManager,
    CBMutableService,
    CBMutableCharacteristic,
    CBUUID,
    CBCharacteristicPropertyWrite,
    CBCharacteristicPropertyWriteWithoutResponse,
    CBCharacteristicPropertyNotify,
    CBAttributePermissionsReadable,
    CBAttributePermissionsWriteable,
    CBAdvertisementDataLocalNameKey,
    CBAdvertisementDataServiceUUIDsKey,
    CBATTErrorSuccess,
    CBManagerStatePoweredOn,
)

SERVICE_UUID = "0000FEED-0000-1000-8000-00805F9B34FB"
RX_UUID      = "0000BEEF-0000-1000-8000-00805F9B34FB"  # mobile -> server
TX_UUID      = "0000FACE-0000-1000-8000-00805F9B34FB"  # server -> mobile (notify)

class BLEPeripheral(NSObject):
    def init(self):
        self = objc.super(BLEPeripheral, self).init()
        if self is None:
            return None
        self._buffer = bytearray()
        self._tx_char = None
        # create CBPeripheralManager; delegate callbacks are delivered to this object
        self._pm = CBPeripheralManager.alloc().initWithDelegate_queue_options_(self, None, None)
        print("CBPeripheralManager created, waiting for state update...")
        return self

    # called when Bluetooth state changes
    def peripheralManagerDidUpdateState_(self, manager):
        state = manager.state()
        print("peripheralManagerDidUpdateState:", state)
        if state == CBManagerStatePoweredOn:
            print("Bluetooth powered ON, publishing service...")
            self._add_service_and_advertise(manager)
        else:
            print("Bluetooth not ready (state=", state, ")")

    def _add_service_and_advertise(self, manager):
        svc_uuid = CBUUID.UUIDWithString_(SERVICE_UUID)
        rx_uuid = CBUUID.UUIDWithString_(RX_UUID)
        tx_uuid = CBUUID.UUIDWithString_(TX_UUID)

        rx_char = CBMutableCharacteristic.alloc().initWithType_properties_value_permissions_(
            rx_uuid,
            CBCharacteristicPropertyWrite | CBCharacteristicPropertyWriteWithoutResponse,
            None,
            CBAttributePermissionsReadable | CBAttributePermissionsWriteable
        )

        tx_char = CBMutableCharacteristic.alloc().initWithType_properties_value_permissions_(
            tx_uuid,
            CBCharacteristicPropertyNotify,
            None,
            CBAttributePermissionsReadable
        )

        self._tx_char = tx_char

        service = CBMutableService.alloc().initWithType_primary_(svc_uuid, True)
        service.setCharacteristics_([rx_char, tx_char])

        manager.addService_(service)
        print("Service added call issued")

    # delegate callback after service added
    def peripheralManager_didAddService_error_(self, manager, service, error):
        if error is None:
            print("Service added OK, starting advertising...")
            svc_uuid = CBUUID.UUIDWithString_(SERVICE_UUID)
            adv = {CBAdvertisementDataLocalNameKey: "GATT_Test_Demo",
                   CBAdvertisementDataServiceUUIDsKey: [svc_uuid]}
            manager.startAdvertising_(adv)
        else:
            print("Error publishing service:", error)

    def peripheralManagerDidStartAdvertising_error_(self, manager, error):
        if error is None:
            print("Advertising started as 'GATT_Test_Demo' (service {})".format(SERVICE_UUID))
        else:
            print("Error starting advertising:", error)

    # called when a central writes to a characteristic
    def peripheralManager_didReceiveWriteRequests_(self, manager, requests):
        for req in requests:
            char = req.characteristic()
            # check if this is our RX characteristic by comparing UUIDs
            if char.UUID().isEqual_(CBUUID.UUIDWithString_(RX_UUID)):
                data = req.value()  # NSData
                # convert NSData -> bytes/bytearray
                try:
                    chunk = bytearray(data)
                except Exception:
                    # fallback: try bytes()
                    chunk = bytearray(bytes(data))
                self._buffer.extend(chunk)
                # process newline delimited JSON frames
                while b'\n' in self._buffer:
                    line, _, rest = self._buffer.partition(b'\n')
                    self._buffer = bytearray(rest)
                    try:
                        text = line.decode('utf-8')
                        obj = json.loads(text)
                        print("Received JSON:", obj)
                        # send an ACK notification
                        self.send_notification(manager, {"ack": True})
                    except Exception as e:
                        print("Error parsing line:", e)
                # respond success
                manager.respondToRequest_withResult_(req, CBATTErrorSuccess)
            else:
                # unknown characteristic — respond success (or error if you prefer)
                manager.respondToRequest_withResult_(req, CBATTErrorSuccess)

    # when a central subscribes to notifications for our TX characteristic
    def peripheralManager_central_didSubscribeToCharacteristic_(self, manager, central, characteristic):
        print("Central subscribed to TX:", central)

    # helper to send notification to all subscribed centrals
    def send_notification(self, manager, obj):
        if self._tx_char is None:
            return
        text = json.dumps(obj) + '\n'
        payload = text.encode('utf-8')
        # Create NSData from bytes (PyObjC will often bridge bytes -> NSData automatically,
        # but we can use NSData.dataWithBytes_length_ to be explicit)
        data = NSData.dataWithBytes_length_(payload, len(payload))
        ok = manager.updateValue_forCharacteristic_onSubscribedCentrals_(data, self._tx_char, None)
        # updateValue... returns True/False depending on whether the value was queued
        print("Sent notification (queued?):", ok)

if __name__ == "__main__":
    peripheral = BLEPeripheral.alloc().init()
    print("Running run loop — press Ctrl-C to quit")
    AppHelper.runConsoleEventLoop()
