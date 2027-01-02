#import "Exceptions.h"
#import <dlfcn.h>
#import <objc/runtime.h>

NSException * _Nullable exceptionIn(void (NS_NOESCAPE ^ _Nonnull act)(void)) {
    @try {
        act();
    } @catch (NSException *exception) {
        return exception;
    }
    return nil;
}

static void (^registered)(NSUndoManager *, id, NSString *, NSArray<NSNumber *> *);

void onRegistering(void (^ _Nonnull act)(NSUndoManager *, id, NSString *, NSArray<NSNumber *> *)) {
    registered = [act copy];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        SEL plain = @selector(registerUndoWithTarget:selector:object:), block = @selector(registerUndoWithTarget:handler:);
        SEL later = @selector(prepareWithInvocationTarget:);
        Method one = class_getInstanceMethod(NSUndoManager.class, plain), two = class_getInstanceMethod(NSUndoManager.class, block);
        Method three = class_getInstanceMethod(NSUndoManager.class, later);
        void (*wasOne)(id, SEL, id, SEL, id) = (void (*)(id, SEL, id, SEL, id))method_getImplementation(one);
        void (*wasTwo)(id, SEL, id, id) = (void (*)(id, SEL, id, id))method_getImplementation(two);
        id (*wasThree)(id, SEL, id) = (id (*)(id, SEL, id))method_getImplementation(three);
        method_setImplementation(one, imp_implementationWithBlock(^(NSUndoManager *steps, id target, SEL name, id object) {
            registered(steps, target, NSStringFromSelector(name), NSThread.callStackReturnAddresses);
            wasOne(steps, plain, target, name, object);
        }));
        method_setImplementation(two, imp_implementationWithBlock(^(NSUndoManager *steps, id target, id handler) {
            registered(steps, target, @"a block", NSThread.callStackReturnAddresses);
            wasTwo(steps, block, target, handler);
        }));
        method_setImplementation(three, imp_implementationWithBlock(^id(NSUndoManager *steps, id target) {
            registered(steps, target, @"a call", NSThread.callStackReturnAddresses);
            return wasThree(steps, later, target);
        }));
    });
}

NSString * _Nonnull partsOf(NSObject * _Nullable one) {
    if (one == nil) return @"gone";
    NSMutableString *all = [NSMutableString stringWithFormat:@"%@ %p", NSStringFromClass(object_getClass(one)), (__bridge void *)one];
    // Only what iOS makes for the steps of a text.
    if (![all containsString:@"Undo"]) return all;
    for (Class kind = object_getClass(one); kind != Nil && kind != NSObject.class; kind = class_getSuperclass(kind)) {
        unsigned count = 0;
        Ivar *parts = class_copyIvarList(kind, &count);
        for (unsigned number = 0; number < count; number++) {
            const char *type = ivar_getTypeEncoding(parts[number]), *name = ivar_getName(parts[number]);
            char *place = (char *)(__bridge void *)one + ivar_getOffset(parts[number]);
            if (type == NULL || name == NULL) continue;
            if (strncmp(type, "{_NSRange", 9) == 0) [all appendFormat:@" %s %@", name, NSStringFromRange(*(NSRange *)place)];
            if (strstr(type, "String\"") != NULL) [all appendFormat:@" %s %@", name, [[object_getIvar(one, parts[number]) description] stringByReplacingOccurrencesOfString:@"\n" withString:@"/"]];
            if (strcmp(type, "q") == 0 || strcmp(type, "Q") == 0) [all appendFormat:@" %s %ld", name, *(long *)place];
            if (strcmp(type, "B") == 0) [all appendFormat:@" %s %d", name, *(BOOL *)place];
        }
        free(parts);
    }
    return all;
}

NSArray<NSString *> * _Nonnull namesOf(NSArray<NSNumber *> * _Nonnull from) {
    NSMutableArray *names = [NSMutableArray array];
    for (NSNumber *place in from) {
        Dl_info info;
        if (names.count > 26 || dladdr((void *)place.unsignedIntegerValue, &info) == 0 || info.dli_sname == NULL) continue;
        [names addObject:@(info.dli_sname)];
    }
    return names;
}
