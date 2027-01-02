#import "Exceptions.h"

NSException * _Nullable exceptionIn(void (NS_NOESCAPE ^ _Nonnull act)(void)) {
    @try {
        act();
    } @catch (NSException *exception) {
        return exception;
    }
    return nil;
}
