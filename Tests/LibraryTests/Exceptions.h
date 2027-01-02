#import <Foundation/Foundation.h>

/// What iOS would stop the app with. Swift cannot catch it.
NSException * _Nullable exceptionIn(void (NS_NOESCAPE ^ _Nonnull act)(void));

// Trial, not for the work branch.

/// Calls `act` before a step is noted, with who can take it back, how, and where the call comes from.
void onRegistering(void (^ _Nonnull act)(NSUndoManager * _Nonnull steps, id _Nonnull target, NSString * _Nonnull name, NSArray<NSNumber *> * _Nonnull from));
/// Ranges, words and numbers in an object of iOS.
NSString * _Nonnull partsOf(NSObject * _Nullable one);
NSArray<NSString *> * _Nonnull namesOf(NSArray<NSNumber *> * _Nonnull from);
