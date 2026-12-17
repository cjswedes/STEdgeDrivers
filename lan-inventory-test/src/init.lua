local Driver = require "st.driver"
local log = require "log"
local capabilities = require "st.capabilities"
local socket = require "cosock.socket"

local CONTROL_DNI = "control"
local PROFILE_CONTROL = "inventory-control"
local PROFILE_A = "inventory-test-a"
local PROFILE_B = "inventory-test-b"

local function is_control(device)
  return device.device_network_id == CONTROL_DNI
end

local function find_control(driver)
  for _, device in ipairs(driver:get_devices()) do
    if is_control(device) then return device end
  end
  return nil
end

local function disco(driver, opts, cont)
  log.info("starting discovery")
  if find_control(driver) ~= nil then
    log.info("control device already exists, not creating any devices")
    return
  end
  if cont() then
    log.info("creating control device")
    driver:try_create_device({
      type = "LAN",
      device_network_id = CONTROL_DNI,
      label = "Inventory Control",
      profile = PROFILE_CONTROL,
      manufacturer = "STEdgeDrivers",
      model = "inventory-control",
      vendor_provided_label = "Inventory Control",
    })
  end
  log.info("discovery over")
end

local function create_test_device(driver)
  -- Unique DNI from time in ms plus a random suffix, so rapid pushes never collide.
  local dni = string.format("test-%d-%04d", math.floor(socket.gettime() * 1000), math.random(0, 9999))
  log.info_with({hub_logs = true}, string.format("creating test device %s", dni))
  driver:try_create_device({
    type = "LAN",
    device_network_id = dni,
    label = string.format("Inventory Test %s", dni),
    profile = PROFILE_A,
    manufacturer = "STEdgeDrivers",
    model = "inventory-test",
    vendor_provided_label = "Inventory Test",
  })
end

local function swap_profile(device)
  local target = device:supports_capability(capabilities.switchLevel) and PROFILE_A or PROFILE_B
  log.info_with({hub_logs = true}, string.format("updating %s profile to %s", device.label, target))
  device:try_update_metadata({profile = target})
end

local function handle_push(driver, device, cmd)
  if is_control(device) then
    create_test_device(driver)
  else
    swap_profile(device)
  end
end

local function handle_on(driver, device, cmd)
  device:emit_event(capabilities.switch.switch.on())
end

local function handle_off(driver, device, cmd)
  device:emit_event(capabilities.switch.switch.off())
end

local function handle_level(driver, device, cmd)
  device:emit_event(capabilities.switchLevel.level(cmd.args.level))
end

local function emit_initial_state(device)
  if is_control(device) then return end
  device:emit_event(capabilities.switch.switch.off())
  if device:supports_capability(capabilities.switchLevel) then
    device:emit_event(capabilities.switchLevel.level(50))
  end
end

local function device_added(driver, device)
  log.info_with({hub_logs = true}, string.format("device added: %s (%s)", device.label, device.device_network_id))
  emit_initial_state(device)
end

local function info_changed(driver, device, event, args)
  -- Fires after a profile update; the new profile may add switchLevel, which needs a value.
  log.info_with({hub_logs = true}, string.format("info changed: %s", device.label))
  emit_initial_state(device)
end

math.randomseed(math.floor(socket.gettime() * 1000))

local driver = Driver("LAN Inventory Test", {
  discovery = disco,
  lifecycle_handlers = {
    added = device_added,
    infoChanged = info_changed,
  },
  capability_handlers = {
    [capabilities.momentary.ID] = {
      [capabilities.momentary.commands.push.NAME] = handle_push,
    },
    [capabilities.switch.ID] = {
      [capabilities.switch.commands.on.NAME] = handle_on,
      [capabilities.switch.commands.off.NAME] = handle_off,
    },
    [capabilities.switchLevel.ID] = {
      [capabilities.switchLevel.commands.setLevel.NAME] = handle_level,
    },
  },
})

driver:run()
