// fx503_hotkeys.m
// Native user-space HID hotkey daemon for ASUS FX503VD (ITE Device(8910), 0x0B05:0x1869)
// No kernel extension or SIP disabling required. Works on macOS Ventura 13+.
// Build: clang -O2 -fobjc-arc -framework Cocoa -framework IOKit -framework ApplicationServices fx503_hotkeys.m -o FX503Hotkeys

#import <Cocoa/Cocoa.h>
#import <IOKit/hid/IOHIDManager.h>
#import <IOKit/hid/IOHIDKeys.h>
#import <IOKit/hidsystem/ev_keymap.h>
#import <ApplicationServices/ApplicationServices.h>
#import <mach/mach_time.h>

static const uint32_t kAsusVendorID  = 0x0B05;
static const uint32_t kFX503ProductID = 0x1869;

static const uint32_t kPageKeyboard        = 0x0007;
static const uint32_t kPageMicrosoftVendor = 0xFF00;
static const uint32_t kPageAsusVendor      = 0xFF31;

static const uint8_t kKbdFeatureReportID   = 0x5A;
static const size_t  kKbdFeatureReportSize = 16;

// AsusVendor (0xFF31) usages
enum {
    kAsusBrightnessDown   = 0x10, // Fn+F7
    kAsusBrightnessUp     = 0x20, // Fn+F8
    kAsusDisplayOff       = 0x35, // Fn+F6
    kAsusROG              = 0x38,
    kAsusTouchpadToggle   = 0x6B, // Fn+F10
    kAsusSleep            = 0x6C, // Fn+F11
    kAsusMicMute          = 0x7C, // Fn+F4
    kAsusRFKill           = 0x88, // Fn+F12
    kAsusFan              = 0x99, // Fn+F5
    kAsusCalc             = 0xB5, // Fn+Enter
    kAsusIlluminationUp   = 0xC4, // Fn+Up
    kAsusIlluminationDown = 0xC5, // Fn+Down
};

// MicrosoftVendor (0xFF00) usages
enum {
    kMsWLAN           = 0xF1,
    kMsBrightnessDown = 0xF2,
    kMsBrightnessUp   = 0xF3,
    kMsDisplayOff     = 0xF4,
};

static BOOL gDebug = NO;
static IOHIDManagerRef gManager = NULL;
static CFMutableSetRef gDevices = NULL;
static NSMutableDictionary<NSNumber *, NSNumber *> *gLastTriggerMs = nil;
static uint8_t gBacklightLevel = 2; // 0..3
static int gSavedInputVolume = 80;
static mach_timebase_info_data_t gTimebaseInfo;

static uint64_t nowMs(void) {
    uint64_t t = mach_absolute_time();
    return (t * gTimebaseInfo.numer) / (gTimebaseInfo.denom * 1000000ULL);
}

static BOOL shouldDebounce(uint32_t usagePage, uint32_t usage, uint64_t windowMs) {
    uint64_t key = ((uint64_t)usagePage << 32) | (uint64_t)usage;
    NSNumber *keyObj = @(key);
    uint64_t now = nowMs();
    NSNumber *prev = gLastTriggerMs[keyObj];
    if (prev != nil && (now - prev.unsignedLongLongValue) < windowMs) {
        return YES;
    }
    gLastTriggerMs[keyObj] = @(now);
    return NO;
}

static void sendFeatureReport(IOHIDDeviceRef device, const uint8_t *buf, size_t len) {
    if (!device) return;
    IOReturn kr = IOHIDDeviceSetReport(device,
                                       kIOHIDReportTypeFeature,
                                       kKbdFeatureReportID,
                                       buf,
                                       (CFIndex)len);
    if (gDebug) {
        fprintf(stderr, "[FX503Hotkeys] SetReport(0x5A, cmd=0x%02X) -> 0x%08X\n", buf[1], kr);
        fflush(stderr);
    }
}

static void initAsusKeyboard(IOHIDDeviceRef device) {
    if (!device) return;
    const uint8_t initReport[kKbdFeatureReportSize] = {
        kKbdFeatureReportID,
        'A', 'S', 'U', 'S', ' ', 'T', 'e', 'c', 'h', '.', 'I', 'n', 'c', '.', 0x00
    };
    sendFeatureReport(device, initReport, sizeof(initReport));
}

static void applyBacklightToDevice(IOHIDDeviceRef device, uint8_t level) {
    if (!device) return;
    uint8_t buf[kKbdFeatureReportSize] = {
        kKbdFeatureReportID, 0xBA, 0xC5, 0xC4, level,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    };
    sendFeatureReport(device, buf, sizeof(buf));
}

static void applyBacklightAll(uint8_t level) {
    if (!gDevices) return;
    CFIndex count = CFSetGetCount(gDevices);
    if (count <= 0) return;
    const void **vals = calloc((size_t)count, sizeof(void *));
    if (!vals) return;
    CFSetGetValues(gDevices, vals);
    for (CFIndex i = 0; i < count; i++) {
        applyBacklightToDevice((IOHIDDeviceRef)vals[i], level);
    }
    free(vals);
}

static void reinitAllDevices(void) {
    if (!gDevices) return;
    CFIndex count = CFSetGetCount(gDevices);
    if (count <= 0) return;
    const void **vals = calloc((size_t)count, sizeof(void *));
    if (!vals) return;
    CFSetGetValues(gDevices, vals);
    for (CFIndex i = 0; i < count; i++) {
        IOHIDDeviceRef dev = (IOHIDDeviceRef)vals[i];
        initAsusKeyboard(dev);
        applyBacklightToDevice(dev, gBacklightLevel);
    }
    free(vals);
}

static void postMediaKey(int key) {
    for (int down = 1; down >= 0; down--) {
        int flags = down ? 0xA00 : 0xB00;
        int data1 = (key << 16) | flags;
        NSEvent *ev = [NSEvent otherEventWithType:NSEventTypeSystemDefined
                                         location:NSMakePoint(0, 0)
                                    modifierFlags:flags
                                        timestamp:0
                                     windowNumber:0
                                          context:nil
                                          subtype:8
                                            data1:data1
                                            data2:-1];
        if (ev) {
            CGEventRef cgEvent = [ev CGEvent];
            if (cgEvent) {
                CGEventPost(kCGHIDEventTap, cgEvent);
            }
        }
    }
}

static NSString *runCommandCapture(NSString *launchPath, NSArray<NSString *> *args) {
    @try {
        NSTask *task = [[NSTask alloc] init];
        task.launchPath = launchPath;
        task.arguments = args;
        NSPipe *outPipe = [NSPipe pipe];
        task.standardOutput = outPipe;
        task.standardError = [NSPipe pipe];
        [task launch];
        NSData *data = [[outPipe fileHandleForReading] readDataToEndOfFile];
        [task waitUntilExit];
        NSString *out = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        return [out stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    } @catch (NSException *ex) {
        if (gDebug) {
            fprintf(stderr, "[FX503Hotkeys] Command failed (%s): %s\n",
                    launchPath.UTF8String, ex.reason.UTF8String);
            fflush(stderr);
        }
        return @"";
    }
}

static void runCommandAsync(NSString *launchPath, NSArray<NSString *> *args) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        runCommandCapture(launchPath, args);
    });
}

static void showNotification(NSString *message) {
    NSString *script = [NSString stringWithFormat:
                        @"display notification \"%@\" with title \"FX503Hotkeys\"", message];
    runCommandCapture(@"/usr/bin/osascript", @[@"-e", script]);
}

static void toggleMicMuteAsync(void) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *volStr = runCommandCapture(@"/usr/bin/osascript",
                                             @[@"-e", @"input volume of (get volume settings)"]);
        int current = volStr.intValue;
        if (volStr.length == 0 || [volStr isEqualToString:@"missing value"]) {
            if (gDebug) {
                fprintf(stderr, "[FX503Hotkeys] Input volume unavailable: '%s'\n", volStr.UTF8String);
                fflush(stderr);
            }
            showNotification(@"无法读取麦克风音量");
            return;
        }
        if (current > 0) {
            gSavedInputVolume = current;
            runCommandCapture(@"/usr/bin/osascript",
                              @[@"-e", @"set volume input volume 0"]);
            showNotification(@"麦克风已静音");
        } else {
            int restore = (gSavedInputVolume > 0) ? gSavedInputVolume : 80;
            NSString *cmd = [NSString stringWithFormat:@"set volume input volume %d", restore];
            runCommandCapture(@"/usr/bin/osascript", @[@"-e", cmd]);
            showNotification([NSString stringWithFormat:@"麦克风已取消静音 (%d%%)", restore]);
        }
    });
}

static NSString *detectWiFiDevice(void) {
    NSString *ports = runCommandCapture(@"/usr/sbin/networksetup", @[@"-listallhardwareports"]);
    NSArray<NSString *> *lines = [ports componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    BOOL inWiFiBlock = NO;
    for (NSString *line in lines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([trimmed hasPrefix:@"Hardware Port:"]) {
            inWiFiBlock = ([trimmed rangeOfString:@"Wi-Fi" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                           [trimmed rangeOfString:@"AirPort" options:NSCaseInsensitiveSearch].location != NSNotFound);
        } else if (inWiFiBlock && [trimmed hasPrefix:@"Device:"]) {
            NSString *dev = [[trimmed substringFromIndex:7] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (dev.length > 0) return dev;
        }
    }
    return nil;
}

static void toggleWiFiAsync(void) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *dev = detectWiFiDevice();
        if (!dev) {
            if (gDebug) {
                fprintf(stderr, "[FX503Hotkeys] Wi-Fi device not found.\n");
                fflush(stderr);
            }
            showNotification(@"未找到 Wi-Fi 接口");
            return;
        }
        NSString *status = runCommandCapture(@"/usr/sbin/networksetup", @[@"-getairportpower", dev]);
        BOOL isOn = ([status rangeOfString:@": On" options:NSCaseInsensitiveSearch].location != NSNotFound);
        NSString *target = isOn ? @"off" : @"on";
        runCommandCapture(@"/usr/sbin/networksetup", @[@"-setairportpower", dev, target]);
        showNotification(isOn ? @"Wi-Fi 已关闭" : @"Wi-Fi 已开启");
        if (gDebug) {
            fprintf(stderr, "[FX503Hotkeys] Wi-Fi (%s) -> %s\n", dev.UTF8String, target.UTF8String);
            fflush(stderr);
        }
    });
}

static BOOL isSpecialKeyboardUsage(uint32_t usage) {
    switch (usage) {
        case 0x46: // Print Screen
        case 0x47: // Scroll Lock
        case 0x48: // Pause/Break
        case 0x53: // Num Lock / Clear
        case 0x58: // Keypad Enter
        case 0x65: // Application
            return YES;
        default:
            return NO;
    }
}

static void handleMatchingDevice(void *context, IOReturn result, void *sender, IOHIDDeviceRef device) {
    (void)context; (void)result; (void)sender;
    if (!device) return;
    CFSetAddValue(gDevices, device);
    if (gDebug) {
        fprintf(stderr, "[FX503Hotkeys] Matched device 0x%04X:0x%04X (total=%ld)\n",
                kAsusVendorID, kFX503ProductID, (long)CFSetGetCount(gDevices));
        fflush(stderr);
    }
    initAsusKeyboard(device);
    applyBacklightToDevice(device, gBacklightLevel);
}

static void handleRemovedDevice(void *context, IOReturn result, void *sender, IOHIDDeviceRef device) {
    (void)context; (void)result; (void)sender;
    if (!device) return;
    CFSetRemoveValue(gDevices, device);
    if (gDebug) {
        fprintf(stderr, "[FX503Hotkeys] Removed device 0x%04X:0x%04X (total=%ld)\n",
                kAsusVendorID, kFX503ProductID, (long)CFSetGetCount(gDevices));
        fflush(stderr);
    }
}

static void handleInputValue(void *context, IOReturn result, void *sender, IOHIDValueRef value) {
    (void)context; (void)result; (void)sender;
    if (!value) return;

    IOHIDElementRef elem = IOHIDValueGetElement(value);
    if (!elem) return;

    uint32_t usagePage = IOHIDElementGetUsagePage(elem);
    uint32_t usage = IOHIDElementGetUsage(elem);
    CFIndex intVal = IOHIDValueGetIntegerValue(value);

    if (gDebug && (usagePage >= 0xFF00 || (usagePage == kPageKeyboard && isSpecialKeyboardUsage(usage)))) {
        fprintf(stderr, "[FX503Hotkeys] HID event: page=0x%04X usage=0x%04X value=%ld\n",
                usagePage, usage, (long)intVal);
        fflush(stderr);
    }

    if (intVal == 0) return;

    if (usagePage == kPageAsusVendor) {
        switch (usage) {
            case kAsusBrightnessDown:
                if (shouldDebounce(usagePage, usage, 60)) return;
                postMediaKey(NX_KEYTYPE_BRIGHTNESS_DOWN);
                break;
            case kAsusBrightnessUp:
                if (shouldDebounce(usagePage, usage, 60)) return;
                postMediaKey(NX_KEYTYPE_BRIGHTNESS_UP);
                break;
            case kAsusDisplayOff:
                if (shouldDebounce(usagePage, usage, 80)) return;
                runCommandAsync(@"/usr/bin/pmset", @[@"displaysleepnow"]);
                break;
            case kAsusSleep:
                if (shouldDebounce(usagePage, usage, 80)) return;
                runCommandAsync(@"/usr/bin/pmset", @[@"sleepnow"]);
                break;
            case kAsusMicMute:
                if (shouldDebounce(usagePage, usage, 80)) return;
                toggleMicMuteAsync();
                break;
            case kAsusRFKill:
                if (shouldDebounce(usagePage, usage, 80)) return;
                toggleWiFiAsync();
                break;
            case kAsusIlluminationUp:
                if (shouldDebounce(usagePage, usage, 60)) return;
                if (gBacklightLevel < 3) {
                    gBacklightLevel++;
                    applyBacklightAll(gBacklightLevel);
                }
                break;
            case kAsusIlluminationDown:
                if (shouldDebounce(usagePage, usage, 60)) return;
                if (gBacklightLevel > 0) {
                    gBacklightLevel--;
                    applyBacklightAll(gBacklightLevel);
                }
                break;
            case kAsusCalc:
                if (shouldDebounce(usagePage, usage, 80)) return;
                runCommandAsync(@"/usr/bin/open", @[@"-a", @"Calculator"]);
                break;
            case kAsusTouchpadToggle:
            case kAsusFan:
            case kAsusROG:
                if (gDebug) {
                    fprintf(stderr, "[FX503Hotkeys] Unsupported vendor key logged: page=0x%04X usage=0x%04X\n",
                            usagePage, usage);
                    fflush(stderr);
                }
                break;
            default:
                break;
        }
    } else if (usagePage == kPageMicrosoftVendor) {
        switch (usage) {
            case kMsBrightnessDown:
                if (shouldDebounce(usagePage, usage, 60)) return;
                postMediaKey(NX_KEYTYPE_BRIGHTNESS_DOWN);
                break;
            case kMsBrightnessUp:
                if (shouldDebounce(usagePage, usage, 60)) return;
                postMediaKey(NX_KEYTYPE_BRIGHTNESS_UP);
                break;
            case kMsDisplayOff:
                if (shouldDebounce(usagePage, usage, 80)) return;
                runCommandAsync(@"/usr/bin/pmset", @[@"displaysleepnow"]);
                break;
            case kMsWLAN:
                if (shouldDebounce(usagePage, usage, 80)) return;
                toggleWiFiAsync();
                break;
            default:
                break;
        }
    }
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        mach_timebase_info(&gTimebaseInfo);
        gLastTriggerMs = [NSMutableDictionary dictionary];
        gDevices = CFSetCreateMutable(kCFAllocatorDefault, 0, &kCFTypeSetCallBacks);

        for (int i = 1; i < argc; i++) {
            if (strcmp(argv[i], "--debug") == 0) {
                gDebug = YES;
            }
        }

        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];

        gManager = IOHIDManagerCreate(kCFAllocatorDefault, kIOHIDOptionsTypeNone);
        if (!gManager) {
            fprintf(stderr, "[FX503Hotkeys] Failed to create IOHIDManager.\n");
            return 1;
        }

        NSDictionary *match = @{
            @kIOHIDVendorIDKey:  @(kAsusVendorID),
            @kIOHIDProductIDKey: @(kFX503ProductID),
        };
        IOHIDManagerSetDeviceMatching(gManager, (__bridge CFDictionaryRef)match);
        IOHIDManagerRegisterDeviceMatchingCallback(gManager, handleMatchingDevice, NULL);
        IOHIDManagerRegisterDeviceRemovalCallback(gManager, handleRemovedDevice, NULL);
        IOHIDManagerRegisterInputValueCallback(gManager, handleInputValue, NULL);
        IOHIDManagerScheduleWithRunLoop(gManager, CFRunLoopGetMain(), kCFRunLoopCommonModes);

        IOReturn openRet = IOHIDManagerOpen(gManager, kIOHIDOptionsTypeNone);
        if (openRet != kIOReturnSuccess) {
            fprintf(stderr, "[FX503Hotkeys] IOHIDManagerOpen failed: 0x%08X (check Input Monitoring permission)\n", openRet);
            fflush(stderr);
        } else if (gDebug) {
            fprintf(stderr, "[FX503Hotkeys] Listening on 0x%04X:0x%04X (debug mode). Press Ctrl+C to exit.\n",
                    kAsusVendorID, kFX503ProductID);
            fflush(stderr);
        }

        [[[NSWorkspace sharedWorkspace] notificationCenter]
            addObserverForName:NSWorkspaceDidWakeNotification
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
                        (void)note;
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                                       dispatch_get_main_queue(), ^{
                            if (gDebug) {
                                fprintf(stderr, "[FX503Hotkeys] System woke up; re-initializing keyboard.\n");
                                fflush(stderr);
                            }
                            reinitAllDevices();
                        });
                    }];

        [NSApp run];
    }
    return 0;
}
