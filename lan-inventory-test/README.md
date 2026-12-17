# LAN Inventory Test

Driver for exercising hub inventory events (device create, device update, profile update).
Based on `lan-simple`.

- **Discovery** creates a single `control` device (`device_network_id = "control"`). If a control
  device already exists, discovery creates nothing.
- **Control device** (`inventory-control` profile) has a `momentary` button. Each push calls
  `try_create_device` for a new LAN test device, which triggers a device create inventory event.
- **Test devices** start on the `inventory-test-a` profile (switch + momentary). Each push on a
  test device's `momentary` button swaps its profile between `inventory-test-a` and
  `inventory-test-b` (switch + switchLevel + momentary) with `try_update_metadata`, which triggers
  a device/profile update inventory event.

```bash
# press the control device button -> new device
smartthings devices:commands <control-device-id> momentary:push --profile staging
# press a test device button -> profile swap
smartthings devices:commands <test-device-id> momentary:push --profile staging
```
