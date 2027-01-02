#import <Foundation/Foundation.h>

/// What iOS would stop the app with. Swift cannot catch it.
NSException * _Nullable exceptionIn(void (NS_NOESCAPE ^ _Nonnull act)(void));
