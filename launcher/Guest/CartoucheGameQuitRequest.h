//
//  CartoucheGameQuitRequest.h
//  Cartouche
//
//  Asks one of nxnative's games, from inside its process, to save what it
//  keeps in memory before it ends (CartoucheGameQuitRequest.m,
//  docs/decisions/262.md): the player quits it from Cartouche. The
//  launcher's harness calls these too (launcher/Harness/Tests/
//  GameQuitTests.swift).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The function called NAME in C, of the program whose Mach-O header IMAGE
/// is in this process's memory, as the program's own table of symbols says;
/// NULL when it has none of that name.
void *_Nullable CartoucheGameQuitFunction(const void *_Nullable image, const char *name);

/// The player quits the game whose program is IMAGE. ENDS is called once the
/// game may end: at once for one that has nothing to save as it ends, or
/// whose nxnative cannot tell. SAVES is called first, once, for one that
/// has: the game was told, and ENDS is called as it says it is done, which
/// it does only while it runs, never paused. Horizon waits 15 seconds, then
/// ends it all the same: so does the caller. Both are called on a queue of
/// this file's, never on the main thread. Asked again before ENDS, nothing
/// is called.
void CartoucheGameQuitAsk(const void *_Nullable image, void (^saves)(void), void (^ends)(void));

/// From now on, the console can ask that of the game whose data folder is
/// named DATAFOLDER and whose program IMAGE gives, by Darwin notifications,
/// which cross from a process to another: it posts CartoucheGameQuit.<data
/// folder>, and has CartoucheGameSaves.<data folder> for an answer, then
/// CartoucheGameEnds.<data folder> (launcher/Sources/CartoucheGameHost.swift).
/// Returns notify's token.
int CartoucheGameQuitListen(const char *dataFolder, const void *_Nullable (^image)(void));

/// As the end of the game's process does: the console no longer has an
/// answer by TOKEN, and the quit under way is forgotten. For the tests.
void CartoucheGameQuitStop(int token);

NS_ASSUME_NONNULL_END
