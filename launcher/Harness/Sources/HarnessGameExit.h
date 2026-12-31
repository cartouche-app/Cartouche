//
//  HarnessGameExit.h
//  CartoucheHarness
//
//  What nxnative tells a game as the player quits it, for the tests of a
//  quit from Cartouche (Tests/GameQuitTests.swift): the harness has no game,
//  so its own program has nxnative's function, dm_oe_request_exit
//  (dm/host/hle_oe.c), by its name and with its answers, which
//  launcher/Guest/CartoucheGameQuitRequest.m finds in the program's table of
//  symbols as it finds a game's.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Whether the harness's games hold Horizon's exit lock, as those that
/// write the player's progress only as they are closed.
extern BOOL HarnessGameHoldsExitLock;

/// How many times a game was told that the player closes it.
int HarnessGameTimesTold(void);

/// The game told so has saved and lets go of the lock: nxnative says so, on
/// the game's own thread, which must not come back to it.
void HarnessGameHasSaved(void);

/// How many times such a thread came back to the game.
int HarnessGameTimesBack(void);

/// The program that has nxnative's function, as its header in memory.
const void *_Nullable HarnessGameProgram(void);

/// No lock, and nothing told, for the next test.
void HarnessGameReset(void);

NS_ASSUME_NONNULL_END
