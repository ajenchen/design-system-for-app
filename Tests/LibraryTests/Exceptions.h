#import <Foundation/Foundation.h>

/// What iOS would stop the app with. Swift cannot catch it.
NSException * _Nullable exceptionIn(void (NS_NOESCAPE ^ _Nonnull act)(void));

/// Trial: says who makes the undo manager forget all steps.
void onForgetting(id _Nonnull undoManager, void (^_Nonnull told)(NSArray<NSString *> *_Nonnull));
