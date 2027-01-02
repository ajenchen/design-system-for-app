// Opens or folds the iPhone Duo simulator (`hinge 180`), or turns it (`hinge landscape-left`). It runs inside the simulator
// (`simctl spawn`) and sends the same events as the controls in Xcode's Device Hub, because simctl has no command for them
// and the phone does not listen to XCUIDevice. Then it waits until the phone reports the angle. A turn reports nothing.
//
// Shortened from hinge_helper.m of https://github.com/artemnovichkov/hinge, which has this license:
//
// MIT License. Copyright (c) 2026 Artem Novichkov
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
// documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
// rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
// persons to whom the Software is furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all copies or substantial portions of the
// Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
// WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
// COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
// OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#import <Foundation/Foundation.h>
#include <mach/mach_time.h>

typedef struct __IOHIDEvent *IOHIDEventRef;
typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;
extern IOHIDEventRef IOHIDEventCreateVendorDefinedEvent(CFAllocatorRef, uint64_t, uint32_t page, uint32_t usage,
                                                        uint32_t version, const uint8_t *, CFIndex, uint32_t);
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreateWithType(CFAllocatorRef, int, CFDictionaryRef);
extern void IOHIDEventSystemClientDispatchEvent(IOHIDEventSystemClientRef, IOHIDEventRef);
extern CFDataRef IOCFSerialize(CFTypeRef, CFOptionFlags);

@interface CMAngle : NSObject
- (float)angleDegrees;
@end

@interface CMAngleManager : NSObject
- (void)startAngleUpdatesToQueue:(NSOperationQueue *)queue handler:(void (^)(CMAngle *))handler;
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL turns = argc > 1 && isalpha(argv[1][0]);
        double degrees = argc > 1 ? atof(argv[1]) : 180;
        __block double reported = -1000;
        CMAngleManager *angles = [NSClassFromString(@"CMAngleManager") new];
        [angles startAngleUpdatesToQueue:NSOperationQueue.new handler:^(CMAngle *angle) { reported = angle.angleDegrees; }];

        NSDictionary *event = @{
            @"provider": @"com.apple.Virtualization.VirtualMachines",
            @"source": turns ? @"orientation-picker-control" : @"hinge-slider-control",
            @"type": turns ? @"enum" : @"range", @"value": turns ? @(argv[1]) : @(degrees),
        };
        NSData *data = CFBridgingRelease(IOCFSerialize((__bridge CFTypeRef)event, 1));
        IOHIDEventSystemClientRef client = IOHIDEventSystemClientCreateWithType(NULL, 4, NULL);
        // A turn has no angle. It counted as 0, and a folded phone that said so in time was never turned.
        for (int attempt = 0; turns ? attempt < 1 : attempt < 10 && fabs(reported - degrees) > 8; attempt++) {
            IOHIDEventSystemClientDispatchEvent(client, IOHIDEventCreateVendorDefinedEvent(
                NULL, mach_absolute_time(), 0xFF61, 0x5B, 0, data.bytes, data.length, 0));
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:2]];
        }
        if (turns) return 0;
        printf("The hinge is at %.0f degrees\n", reported);
        return fabs(reported - degrees) > 8;
    }
}
