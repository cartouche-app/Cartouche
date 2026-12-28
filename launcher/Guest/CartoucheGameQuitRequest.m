//
//  CartoucheGameQuitRequest.m
//  Cartouche
//
//  Some games keep the player's progress in memory and write it only as the
//  player closes them. On a Switch, such a game takes Horizon's exit lock
//  (nn::oe::EnterExitRequestHandlingSection); as the player closes the
//  software, Horizon tells it so, and waits for it to let go of the lock, 15
//  seconds at most. nxnative does the same for its own Quit Game and for
//  the Mac's (dm_oe_request_exit, dm/host/hle_oe.c, since its commit
//  d36f4a171 of 12 December 2026), not when the game's process is ended
//  from outside, as Cartouche ended it: what the game had in memory was
//  lost (docs/decisions/262.md).
//
//  nxnative's function answers 0 for a game that holds no lock, which may
//  end at once; otherwise it tells the game, and calls the function it was
//  given as the game lets go of the lock, on the game's own thread, which
//  must never go back to the game.
//
//  The game's program exports no function, so that dlsym does not find
//  this one, but it keeps its table of symbols, by which nxnative names the
//  functions of a crash (dladdr, dm/host/crash.c): the function is looked
//  for there. A program built from an older nxnative does not have it, nor,
//  maybe, one built for the iPhone before 22 December 2026, when nxnative's
//  own Quit Game first called it there. The game then ends at once, as
//  before.
//
//  app/scripts/prepare.sh copies this folder into LiveContainer's Tweaks
//  folder, which builds into LiveContainerShared, loaded in every
//  LiveContainer process. CartoucheGameQuit.m calls this behind the
//  console, and CartoucheGameInPlace.m in Cartouche's place. It needs
//  neither LiveContainer nor a game.
//

@import Foundation;
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <notify.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#import "CartoucheGameQuitRequest.h"

void *CartoucheGameQuitFunction(const void *image, const char *name) {
    const struct mach_header_64 *header = image;
    if (!header || header->magic != MH_MAGIC_64) return NULL;
    const struct symtab_command *table = NULL;
    const struct segment_command_64 *text = NULL;
    const struct segment_command_64 *linkedit = NULL;
    const struct load_command *command = (const struct load_command *)(header + 1);
    for (uint32_t index = 0; index < header->ncmds; index++) {
        if (command->cmd == LC_SYMTAB) {
            table = (const struct symtab_command *)command;
        } else if (command->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *segment = (const struct segment_command_64 *)command;
            if (strcmp(segment->segname, SEG_TEXT) == 0) text = segment;
            if (strcmp(segment->segname, SEG_LINKEDIT) == 0) linkedit = segment;
        }
        command = (const struct load_command *)((const char *)command + command->cmdsize);
    }
    if (!table || !text || !linkedit) return NULL;
    // Where the program is in memory, against where it was linked to be;
    // the table gives its symbols and their names by their place in the
    // file, in its last segment.
    intptr_t slide = (intptr_t)header - (intptr_t)text->vmaddr;
    const char *file = (const char *)((intptr_t)linkedit->vmaddr + slide - (intptr_t)linkedit->fileoff);
    const struct nlist_64 *symbols = (const struct nlist_64 *)(file + table->symoff);
    const char *names = file + table->stroff;
    for (uint32_t index = 0; index < table->nsyms; index++) {
        const struct nlist_64 *symbol = &symbols[index];
        // Defined in the program, rather than a debugger's or another's.
        if ((symbol->n_type & N_STAB) || (symbol->n_type & N_TYPE) != N_SECT) continue;
        if (symbol->n_un.n_strx >= table->strsize) continue;
        // A C function's symbol is its name after an underscore.
        const char *symbolName = names + symbol->n_un.n_strx;
        if (symbolName[0] == '_' && strcmp(symbolName + 1, name) == 0) return (void *)((intptr_t)symbol->n_value + slide);
    }
    return NULL;
}

/// nxnative's dm_oe_request_exit.
typedef int (*CartoucheGameQuitRequest)(void (*done)(void));

static dispatch_queue_t CartoucheGameQuitQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("cartouche.quit", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,
                                                                                               QOS_CLASS_USER_INITIATED, 0));
    });
    return queue;
}

/// What the quit under way calls once the game may end, nil without one: on
/// the queue alone.
static void (^gameEnds)(void);

/// The game may end.
static void CartoucheGameQuitEnds(void) {
    void (^ends)(void) = gameEnds;
    gameEnds = nil;
    if (ends) ends();
}

/// nxnative calls this on the game's own thread, which stays here: the game
/// has saved, and goes no further.
static void CartoucheGameQuitDone(void) {
    dispatch_async(CartoucheGameQuitQueue(), ^{
        CartoucheGameQuitEnds();
    });
    for (;;) pause();
}

void CartoucheGameQuitAsk(const void *image, void (^saves)(void), void (^ends)(void)) {
    dispatch_async(CartoucheGameQuitQueue(), ^{
        if (gameEnds) return;
        gameEnds = [ends copy];
        CartoucheGameQuitRequest request = (CartoucheGameQuitRequest)CartoucheGameQuitFunction(image, "dm_oe_request_exit");
        if (request && request(CartoucheGameQuitDone)) {
            NSLog(@"[Cartouche] the player quits the game, which saves before it ends");
            saves();
            return;
        }
        NSLog(@"[Cartouche] the player quits the game, which %@",
              request ? @"has nothing to save as it ends" : @"cannot tell whether it has something to save as it ends");
        CartoucheGameQuitEnds();
    });
}

int CartoucheGameQuitListen(const char *dataFolder, const void *(^image)(void)) {
    char *asks = NULL, *saves = NULL, *ends = NULL;
    int token = NOTIFY_TOKEN_INVALID;
    if (asprintf(&asks, "CartoucheGameQuit.%s", dataFolder) < 0
        || asprintf(&saves, "CartoucheGameSaves.%s", dataFolder) < 0
        || asprintf(&ends, "CartoucheGameEnds.%s", dataFolder) < 0) return token;
    // Never on the main thread, which the game may keep busy.
    notify_register_dispatch(asks, &token, CartoucheGameQuitQueue(), ^(int heard) {
        CartoucheGameQuitAsk(image(), ^{
            notify_post(saves);
        }, ^{
            notify_post(ends);
        });
    });
    free(asks);
    return token;
}

void CartoucheGameQuitStop(int token) {
    notify_cancel(token);
    dispatch_sync(CartoucheGameQuitQueue(), ^{
        gameEnds = nil;
    });
}
