#import "Exceptions.h"
#import <objc/runtime.h>

NSException * _Nullable exceptionIn(void (NS_NOESCAPE ^ _Nonnull act)(void)) {
    @try {
        act();
    } @catch (NSException *exception) {
        return exception;
    }
    return nil;
}

void onForgetting(id undoManager, void (^told)(NSArray<NSString *> *)) {
    Class class = object_getClass(undoManager);
    SEL selector = @selector(removeAllActions);
    Method method = class_getInstanceMethod(class, selector);
    void (*before)(id, SEL) = (void (*)(id, SEL))method_getImplementation(method);
    IMP now = imp_implementationWithBlock(^(id me) {
        told(NSThread.callStackSymbols);
        before(me, selector);
    });
    class_replaceMethod(class, selector, now, method_getTypeEncoding(method));
}
