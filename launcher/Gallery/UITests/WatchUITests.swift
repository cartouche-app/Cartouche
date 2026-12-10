//
//  WatchUITests.swift
//  CartoucheGalleryUITests
//
//  What the watch on the gallery's main thread makes of where it found the
//  main thread (GalleryHeldBy.swift, which this target builds too), on
//  stacks the CI's Macs saw, as gallery-main-thread.txt has them: Metal
//  building RenderBox's pipelines does not count, and all the rest that
//  did still does. These tests launch no gallery, and weigh next to
//  nothing in parts.py's shares, which go by the seconds each class's
//  tests take (uitests-seconds.json).
//

import XCTest

final class WatchUITests: XCTestCase {
    /// What held the main thread, told from where the watch found it: Metal
    /// building a pipeline for RenderBox as Core Animation commits does not
    /// count; Metal building one for the gallery's own code, the gallery
    /// held, and RenderBox's own work and waits still count; the tests'
    /// queries still do not.
    func testWhatHeldTheMainThreadIsToldFromItsStack() {
        // Metal compiling a pipeline's functions for RenderBox, waiting
        // for its compiler: 1206 ms of the 2497 ms that failed SavesUITests
        // on 1 December, at 16:28Z, 2194 ms of which were Metal's.
        let compiling = Stack(Self.compilingAFunction)
        XCTAssertEqual(compiling.heldBy, .metal, "Metal compiling for RenderBox")
        XCTAssertEqual(compiling.symbolsAsked, ["RenderBox"], "only RenderBox's frame is looked up in dyld's symbols")
        // Metal linking the pipeline, through the simulator's MTLSimDriver:
        // the same wait.
        XCTAssertEqual(Stack(Self.linkingAPipeline).heldBy, .metal, "Metal linking for RenderBox")
        // The same wait, had the gallery's own code had RenderBox draw, as
        // SwiftUI's ImageRenderer does.
        let rendered = Stack(Self.compilingAFunction).replacing(from: "QuartzCore", upTo: "CoreFoundation", with: [
            "SwiftUI $s7SwiftUI13ImageRendererC7cgImageSo10CGImageRefaSgvg + 311",
            "CartoucheGallery.debug.dylib $s16CartoucheGallery0B5AlbumV5coverSo7UIImageCSgvg + 87",
        ])
        XCTAssertEqual(rendered.heldBy, .gallery, "Metal building a pipeline the gallery asked for")
        // Metal called by the gallery's own code, not by RenderBox.
        let own = Stack(Self.compilingAFunction).replacing(from: "RenderBox", upTo: "CoreFoundation", with: [
            "CartoucheGallery.debug.dylib $s16CartoucheGallery0A6DeviceO9supportedSbvgZ + 64",
        ])
        XCTAssertEqual(own.heldBy, .gallery, "the gallery's own call to Metal")
        // RenderBox making a pipeline, its innermost frame calling no Metal.
        let renderBox = Stack(Self.linkingAPipeline).replacing(from: "libsystem_kernel.dylib", upTo: "RenderBox", with: [
            "libsystem_malloc.dylib malloc + 23",
        ])
        XCTAssertEqual(renderBox.heldBy, .gallery, "RenderBox's own work")
        // RenderBox waiting for an image as Core Animation commits, 194 ms
        // of the 2063 ms that failed SystemUITests on 1 December, at 16:38Z.
        XCTAssertEqual(Stack(Self.waitingForAnImage).heldBy, .gallery, "RenderBox waiting for an image")
        // The main thread held on purpose, as testTheWatchSeesTheMainThreadHeld
        // has it.
        XCTAssertEqual(Stack(Self.held).heldBy, .gallery, "the main thread held")
        // XCTest asking for the screen's elements, from the run loop.
        XCTAssertEqual(Stack(Self.answeringTheTests).heldBy, .theTests, "the tests' queries")
    }

    /// How a wait splits: each look stands for the time until the next
    /// one, the first from the question; what Metal held does not count,
    /// all the rest that did still does. On a Mac short of memory, under
    /// 45 % of it free, that rest counts from 4 s alone; on any other, and
    /// where the memory free is not known, from the start, as before; and a
    /// process of the simulator reads the Mac's memory free, as the watch
    /// does in the gallery's (decision 226).
    func testAWaitSplitsIntoWhatCountsAndWhatDoesNot() {
        // Metal alone: nothing counts, and the readout says how long.
        let metal = GalleryWaitParts(of: 2.938, looks: [(at: 0.2, heldBy: .metal), (at: 1.0, heldBy: .metal)])
        XCTAssertEqual(metal.own, 0, accuracy: 0.0001)
        XCTAssertEqual(metal.metal, 2.938, accuracy: 0.0001)
        // Partly Metal: the rest counts.
        let partly = GalleryWaitParts(of: 2.5, looks: [(at: 0.2, heldBy: .gallery), (at: 0.3, heldBy: .metal),
                                                       (at: 1.0, heldBy: .metal), (at: 2.4, heldBy: .gallery)])
        XCTAssertEqual(partly.own, 0.4, accuracy: 0.0001)
        XCTAssertEqual(partly.metal, 2.1, accuracy: 0.0001)
        XCTAssertEqual(partly.tests, 0, accuracy: 0.0001)
        // The gallery's throughout: it counts whole, as before.
        let gallery = GalleryWaitParts(of: 2.2, looks: [(at: 0.2, heldBy: .gallery), (at: 1.5, heldBy: .gallery)])
        XCTAssertEqual(gallery.own, 2.2, accuracy: 0.0001)
        XCTAssertEqual(gallery.metal + gallery.tests, 0, accuracy: 0.0001)
        // The tests' accessibility and Metal together never stand for more
        // than the wait.
        let both = GalleryWaitParts(of: 1.0, looks: [(at: 0.2, heldBy: .theTests), (at: 0.6, heldBy: .metal),
                                                     (at: 1.4, heldBy: .metal)])
        XCTAssertEqual(both.tests, 0.6, accuracy: 0.0001)
        XCTAssertEqual(both.metal, 0.4, accuracy: 0.0001)
        XCTAssertEqual(both.own, 0, accuracy: 0.0001)
        // The waits that failed SavesUITests and StorageUITests on a Mac of
        // macOS 27.2.1 with 35 % of its memory free, on 10 December
        // (Launcher screens, run 48565654877): named apart, not counted.
        XCTAssertFalse(GalleryShortOfMemory.counts(2.359, free: 35))
        XCTAssertFalse(GalleryShortOfMemory.counts(3.131, free: 35))
        XCTAssertFalse(GalleryShortOfMemory.counts(3.999, free: 44))
        // From 4 s, it counts: SystemUITests' 6973 ms, on such a Mac with
        // 29 % free, the same day.
        XCTAssertTrue(GalleryShortOfMemory.counts(4, free: 35))
        XCTAssertTrue(GalleryShortOfMemory.counts(6.973, free: 29))
        // From 45 % free, and where it is not known, every wait counts, as
        // the 2179 ms that failed ConsoleUITests in the full test pass of
        // 0.21.1, on a Mac of macOS 27.0.1 with 54 to 64 % free as it built
        // the gallery.
        XCTAssertTrue(GalleryShortOfMemory.counts(2.179, free: 64))
        XCTAssertTrue(GalleryShortOfMemory.counts(2, free: 45))
        XCTAssertTrue(GalleryShortOfMemory.counts(2.359, free: nil))
        // Read here, in a process of the same simulator as the gallery.
        let free = GalleryShortOfMemory.free()
        print("== The Mac's memory free, as the watch reads it: \(free.map { "\($0) %" } ?? "unknown")")
        XCTAssertNotNil(free, "A process of the simulator cannot read the Mac's memory free: the watch would count every wait")
    }

    // MARK: Stacks the CI's Macs saw

    /// Where gallery-main-thread.txt said the main thread was, a frame a
    /// line, "image symbol + offset", the innermost first.
    private struct Stack {
        static let gallery = "/Users/runner/Library/Developer/CoreSimulator/Devices/UDID/data/Containers/Bundle/Application/APP/CartoucheGallery.app/"

        let lines: [String]
        private let asked = Asked()

        init(_ text: String) {
            lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }

        private init(lines: [String]) { self.lines = lines }

        /// The image of each frame, as the watch has it: the gallery's in
        /// its bundle, iOS's in its frameworks.
        var images: [String] {
            lines.map { line in
                let name = line.hasPrefix("0x") ? "" : String(line.prefix { $0 != " " })
                if name.isEmpty { return "" }
                return name.hasPrefix("CartoucheGallery") ? Self.gallery + name : "/System/Library/Frameworks/\(name).framework/\(name)"
            }
        }

        var heldBy: GalleryHeldBy {
            let names = lines.map { String($0.prefix { $0 != " " }) }
            return GalleryHeldBy.of(images: images, symbol: { index in
                asked.names.append(names[index])
                let words = lines[index].split(separator: " ")
                return words.count > 1 ? String(words[1]) : nil
            }, gallery: Self.gallery)
        }

        /// The images whose frames' symbols were asked for.
        var symbolsAsked: [String] { asked.names }

        /// The stack with the frames from the first in image FROM up to the
        /// first after it in image UPTO put in place of FRAMES.
        func replacing(from: String, upTo: String, with frames: [String]) -> Stack {
            guard let start = lines.firstIndex(where: { $0.hasPrefix(from + " ") }),
                  let end = lines[(start + 1)...].firstIndex(where: { $0.hasPrefix(upTo + " ") }) else {
                XCTFail("no frame of \(from) before one of \(upTo)")
                return self
            }
            return Stack(lines: Array(lines[..<start]) + frames + Array(lines[end...]))
        }

        private final class Asked { var names: [String] = [] }
    }

    /// SavesUITests.testASaveFromTheSwitchComesInAndTheGamesGoesBackToIt,
    /// 1 December, 16:28Z: Metal compiling a function of a pipeline for
    /// RenderBox, waiting for its compiler.
    private static let compilingAFunction = #"""
        libsystem_kernel.dylib kevent_id + 8
        libdispatch.dylib _dispatch_kq_poll + 215
        libdispatch.dylib _dispatch_event_loop_wait_for_ownership + 575
        libdispatch.dylib __DISPATCH_WAIT_FOR_QUEUE__ + 451
        libdispatch.dylib _dispatch_sync_f_slow + 163
        Metal _ZN20MTLCompilerScheduler12buildRequestEjNSt3__110shared_ptrI18MTLCompilerRequestEEbP11objc_objectU13block_pointerFv16MTLCompilerErrorPU27objcproto16OS_dispatch_data8NSObjectPKcE + 1343
        Metal _ZN20MTLCompilerScheduler12buildRequestEjP18MTLCompilerRequestbP11objc_objectU13block_pointerFv16MTLCompilerErrorPU27objcproto16OS_dispatch_data8NSObjectPKcE + 119
        Metal -[_MTLFunctionInternal newSpecializedFunctionWithDescriptor:destinationArchive:functionCache:sync:compilerTask:completionHandler:] + 2003
        Metal -[_MTLFunctionInternal newSpecializedFunctionWithDescriptor:destinationArchive:functionCache:compilerTask:error:] + 163
        Metal -[_MTLLibrary newSpecializedFunctionWithDescriptorInternal:destinationArchive:functionCache:error:] + 91
        Metal -[_MTLLibrary newFunctionWithDescriptor:destinationArchive:error:] + 55
        RenderBox _ZZN2RB6Device31make_render_pipeline_descriptorENS_20FormattedRenderStateEPU21objcproto10MTLLibrary11objc_objectPU27objcproto16MTLBinaryArchive11objc_objectP27MTLRenderPipelineDescriptorPNS_16JSONPipelineDataEPNS_8objc_ptrIP25MTLFunctionConstantValuesEEENK3$_0clINS_12_GLOBAL__N_118shader_description2FnEP21MTLFunctionDescriptorEEDabRKT_T0_ + 367
        RenderBox _ZN2RB6Device31make_render_pipeline_descriptorENS_20FormattedRenderStateEPU21objcproto10MTLLibrary11objc_objectPU27objcproto16MTLBinaryArchive11objc_objectP27MTLRenderPipelineDescriptorPNS_16JSONPipelineDataEPNS_8objc_ptrIP25MTLFunctionConstantValuesEE + 787
        RenderBox _ZN2RB6Device21render_pipeline_stateENS_20FormattedRenderStateERKNS_13shared_vectorIPKNS_8FunctionEE8snapshotEjj + 1087
        RenderBox _ZN2RB11RenderQueue6encodeERNS0_12EncoderStateE + 2363
        RenderBox _ZN2RB11RenderFrame6encodeERNS0_11EncoderDataERNS_11RenderQueueE + 555
        RenderBox _ZZN2RB11RenderFrame10flush_passERNS_10RenderPassEbEN3$_18__invokeEPv + 43
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_lane_barrier_sync_invoke_and_complete + 91
        RenderBox _ZN2RB11RenderFrame10flush_passERNS_10RenderPassEb + 351
        RenderBox _ZN2RB10RenderPassD2Ev + 35
        RenderBox _ZN2RB11DisplayList11RenderState13PackedTexture6renderEPvj + 443
        RenderBox _ZN2RB17RenderTaskTexture19render_dependenciesEPvj + 87
        RenderBox _ZN2RB11DisplayList11RenderState11RootTexture6renderEPvj + 111
        RenderBox _ZN2RB11DisplayList11RenderStateD2Ev + 459
        RenderBox _ZN2RB18SharedSurfaceGroup21render_updates_deviceERNS_6vectorINS0_13SurfaceUpdateELm4EjEE + 927
        RenderBox _ZZN2RB18SharedSurfaceGroup14render_updatesEvEN3$_08__invokeEPv + 27
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_lane_barrier_sync_invoke_and_complete + 91
        RenderBox _ZN2RB18SharedSurfaceGroup14render_updatesEv + 743
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_lane_barrier_sync_invoke_and_complete + 91
        QuartzCore _ZN2CA11Transaction19run_commit_handlersE18CATransactionPhase + 111
        QuartzCore _ZN2CA7Context18commit_transactionEPNS_11TransactionEdPd + 811
        QuartzCore _ZN2CA11Transaction6commitEv + 631
        QuartzCore _ZN2CA11Transaction5flushEv + 79
        QuartzCore _ZN2CA11Transaction25flush_as_runloop_observerEb + 67
        UIKitCore _UIApplicationFlushCATransaction + 47
        UIKitCore __setupUpdateSequence_block_invoke_2 + 355
        UIKitCore _UIUpdateSequenceRunNext + 119
        UIKitCore schedulerStepScheduledMainSectionContinue + 43
        UpdateCycle _ZN2UC10DriverCore18continueProcessingEv + 127
        CoreFoundation __CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE0_PERFORM_FUNCTION__ + 23
        CoreFoundation __CFRunLoopDoSource0 + 167
        CoreFoundation __CFRunLoopDoSources0 + 219
        CoreFoundation __CFRunLoopRun + 759
        CoreFoundation _CFRunLoopRunSpecificWithOptions + 495
        GraphicsServices GSEventRunModal + 115
        UIKitCore UIApplicationMain + 123
        SwiftUI $s7SwiftUI17KitRendererCommon33_ACC2C5639A7D76F611E170E831FCA491LLys5NeverOyXlXpFAESpySpys4Int8VGSgGXEfU_ + 163
        SwiftUI $s7SwiftUI6runAppys5NeverOxAA0D0RzlF + 203
        SwiftUI $s7SwiftUI3AppPAAE4mainyyFZ + 147
        CartoucheGallery.debug.dylib $s16CartoucheGallery0aB3AppV5$mainyyFZ + 39
        CartoucheGallery.debug.dylib __debug_main_executable_dylib_entry_point + 11
        dyld dyld-internal + 19
        0x102be1e80
        """#

    /// The same test, the same wait: Metal linking the pipeline for
    /// RenderBox, in the simulator's MTLSimDriver.
    private static let linkingAPipeline = #"""
        libsystem_kernel.dylib mach_msg2_trap + 8
        libsystem_kernel.dylib mach_msg2_internal + 71
        libsystem_kernel.dylib mach_msg_overwrite + 483
        libsystem_kernel.dylib mach_msg + 19
        libdispatch.dylib _dispatch_mach_send_and_wait_for_reply + 563
        libdispatch.dylib dispatch_mach_send_with_result_and_wait_for_reply + 55
        libxpc.dylib xpc_connection_send_message_with_reply_sync + 295
        MTLSimDriver _Z27sendXPCMessageWithReplySyncPU24objcproto13OS_xpc_object8NSObjectS1_ + 47
        MTLSimDriver _Z25dispatchOperationWihReplyPU24objcproto13OS_xpc_object8NSObjectPU27objcproto16OS_dispatch_dataS_yU13block_pointerFvS1_EU13block_pointerFvPKvmE + 155
        MTLSimDriver -[MTLSimDevice newRenderPipelineWithDescriptor:vertexVariant:fragmentVariant:errorMessage:] + 327
        Metal _Z17newRenderPipelineP16MTLProgramObjectP18MTLFunctionVariantS0_S2_S0_S2_PU27objcproto16OS_dispatch_data8NSObjectS0_S2_S5_P10_MTLDeviceS5_P27MTLRenderPipelineDescriptormmPP27MTLRenderPipelineReflectionP19NSMutableDictionaryS5_S5_U13block_pointerFvPU33objcproto22MTLRenderPipelineState11objc_objectSB_P7NSErrorEPSI_ + 139
        Metal __279-[MTLCompiler createVertexStageAndLinkPipelineWithFragment:fragmentVariant:vertexFunction:serializedVertexDescriptor:descriptor:airDescriptor:destinationArchive:options:reflection:compileStatistics:fragmentCompileTimeData:pipelineArchiverId:error:compilerTask:completionHandler:]_block_invoke_5 + 263
        Metal -[MTLCompiler createVertexStageAndLinkPipelineWithFragment:fragmentVariant:vertexFunction:serializedVertexDescriptor:descriptor:airDescriptor:destinationArchive:options:reflection:compileStatistics:fragmentCompileTimeData:pipelineArchiverId:error:compilerTask:completionHandler:] + 1535
        Metal __141-[MTLCompiler newRenderPipelineStateWithDescriptorInternal:options:reflection:destinationBinaryArchive:error:compilerTask:completionHandler:]_block_invoke_5 + 231
        Metal -[MTLCompiler newRenderPipelineStateWithDescriptorInternal:options:reflection:destinationBinaryArchive:error:compilerTask:completionHandler:] + 2383
        Metal -[MTLCompiler newRenderPipelineStateWithDescriptorInternal:options:reflection:destinationBinaryArchive:error:completionHandler:] + 23
        RenderBox _ZN2RB6Device21render_pipeline_stateENS_20FormattedRenderStateERKNS_13shared_vectorIPKNS_8FunctionEE8snapshotEjj + 1363
        RenderBox _ZN2RB11RenderQueue6encodeERNS0_12EncoderStateE + 2363
        RenderBox _ZN2RB11RenderFrame6encodeERNS0_11EncoderDataERNS_11RenderQueueE + 555
        RenderBox _ZZN2RB11RenderFrame10flush_passERNS_10RenderPassEbEN3$_18__invokeEPv + 43
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_lane_barrier_sync_invoke_and_complete + 91
        RenderBox _ZN2RB11RenderFrame10flush_passERNS_10RenderPassEb + 351
        RenderBox _ZN2RB10RenderPassD2Ev + 35
        RenderBox _ZN2RB11DisplayList11RenderState13PackedTexture6renderEPvj + 443
        RenderBox _ZN2RB17RenderTaskTexture19render_dependenciesEPvj + 87
        RenderBox _ZN2RB11DisplayList11RenderState11RootTexture6renderEPvj + 111
        RenderBox _ZN2RB11DisplayList11RenderStateD2Ev + 459
        RenderBox _ZN2RB18SharedSurfaceGroup21render_updates_deviceERNS_6vectorINS0_13SurfaceUpdateELm4EjEE + 927
        RenderBox _ZZN2RB18SharedSurfaceGroup14render_updatesEvEN3$_08__invokeEPv + 27
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_lane_barrier_sync_invoke_and_complete + 91
        RenderBox _ZN2RB18SharedSurfaceGroup14render_updatesEv + 743
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_lane_barrier_sync_invoke_and_complete + 91
        QuartzCore _ZN2CA11Transaction19run_commit_handlersE18CATransactionPhase + 111
        QuartzCore _ZN2CA7Context18commit_transactionEPNS_11TransactionEdPd + 811
        QuartzCore _ZN2CA11Transaction6commitEv + 631
        QuartzCore _ZN2CA11Transaction5flushEv + 79
        QuartzCore _ZN2CA11Transaction25flush_as_runloop_observerEb + 67
        UIKitCore _UIApplicationFlushCATransaction + 47
        UIKitCore __setupUpdateSequence_block_invoke_2 + 355
        UIKitCore _UIUpdateSequenceRunNext + 119
        UIKitCore schedulerStepScheduledMainSectionContinue + 43
        UpdateCycle _ZN2UC10DriverCore18continueProcessingEv + 127
        CoreFoundation __CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE0_PERFORM_FUNCTION__ + 23
        CoreFoundation __CFRunLoopDoSource0 + 167
        CoreFoundation __CFRunLoopDoSources0 + 219
        CoreFoundation __CFRunLoopRun + 759
        CoreFoundation _CFRunLoopRunSpecificWithOptions + 495
        GraphicsServices GSEventRunModal + 115
        UIKitCore UIApplicationMain + 123
        SwiftUI $s7SwiftUI17KitRendererCommon33_ACC2C5639A7D76F611E170E831FCA491LLys5NeverOyXlXpFAESpySpys4Int8VGSgGXEfU_ + 163
        SwiftUI $s7SwiftUI6runAppys5NeverOxAA0D0RzlF + 203
        SwiftUI $s7SwiftUI3AppPAAE4mainyyFZ + 147
        CartoucheGallery.debug.dylib $s16CartoucheGallery0aB3AppV5$mainyyFZ + 39
        CartoucheGallery.debug.dylib __debug_main_executable_dylib_entry_point + 11
        dyld dyld-internal + 19
        0x102be1e80
        """#

    /// SystemUITests.testAnotherInstalledAppOpensAndUninstallsFromTheSystemPage,
    /// 1 December, 16:38Z: RenderBox waiting for an image.
    private static let waitingForAnImage = #"""
        libsystem_kernel.dylib __psynch_cvwait + 8
        libsystem_pthread.dylib _pthread_cond_wait + 971
        libc++.1.dylib _ZNSt3__118condition_variable15__do_timed_waitERNS_11unique_lockINS_5mutexEEENS_6chrono10time_pointINS5_12system_clockENS5_8durationIxNS_5ratioILl1ELl1000000000EEEEEEE + 99
        RenderBox _ZNSt3__118condition_variable8wait_forB9fqn220106IxNS_5ratioILl1ELl1000000000EEEEENS_9cv_statusERNS_11unique_lockINS_5mutexEEERKNS_6chrono8durationIT_T0_EE + 195
        RenderBox _ZNSt3__118condition_variable10wait_untilB9fqn220106INS_6chrono12steady_clockENS2_8durationIxNS_5ratioILl1ELl1000000000EEEEEEENS_9cv_statusERNS_11unique_lockINS_5mutexEEERKNS2_10time_pointIT_T0_EE + 75
        RenderBox _ZN2RB13ImageProvider10wait_phaseENS0_5PhaseE + 383
        RenderBox _ZN2RB13ImageProvider14copy_iosurfaceEPK14__CFDictionary + 23
        QuartzCore _ZN2CA6Render10copy_imageEP7CGImageP12CGColorSpacejdd + 2019
        QuartzCore _ZN2CA6Render13prepare_imageEP7CGImageP12CGColorSpacejd + 19
        QuartzCore _ZN2CA5Layer16prepare_contentsEP7CALayerPNS_11TransactionE + 215
        QuartzCore _ZN2CA5Layer14prepare_commitEPNS_11TransactionE + 263
        QuartzCore _ZN2CA7Context18commit_transactionEPNS_11TransactionEdPd + 647
        QuartzCore _ZN2CA11Transaction6commitEv + 631
        QuartzCore _ZN2CA11Transaction5flushEv + 79
        UIKitCore _UIApplicationFlushCATransaction + 79
        UIKitCore __setupUpdateSequence_block_invoke_2 + 355
        UIKitCore _UIUpdateSequenceRunNext + 119
        UIKitCore schedulerStepScheduledMainSectionContinue + 43
        UpdateCycle _ZN2UC10DriverCore18continueProcessingEv + 127
        CoreFoundation __CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE0_PERFORM_FUNCTION__ + 23
        CoreFoundation __CFRunLoopDoSource0 + 167
        CoreFoundation __CFRunLoopDoSources0 + 219
        CoreFoundation __CFRunLoopRun + 759
        CoreFoundation _CFRunLoopRunSpecificWithOptions + 495
        GraphicsServices GSEventRunModal + 115
        UIKitCore UIApplicationMain + 123
        SwiftUI $s7SwiftUI17KitRendererCommon33_ACC2C5639A7D76F611E170E831FCA491LLys5NeverOyXlXpFAESpySpys4Int8VGSgGXEfU_ + 163
        SwiftUI $s7SwiftUI6runAppys5NeverOxAA0D0RzlF + 203
        SwiftUI $s7SwiftUI3AppPAAE4mainyyFZ + 147
        CartoucheGallery.debug.dylib $s16CartoucheGallery0aB3AppV5$mainyyFZ + 39
        CartoucheGallery.debug.dylib __debug_main_executable_dylib_entry_point + 11
        dyld dyld-internal + 19
        0x102af9e80
        """#

    /// ConsoleUITests.testTheWatchSeesTheMainThreadHeld, 1 December, 16:16Z:
    /// the main thread held on purpose for 1.5 s.
    private static let held = #"""
        libsystem_kernel.dylib __semwait_signal + 8
        libsystem_c.dylib nanosleep + 215
        Foundation +[NSThread sleepForTimeInterval:] + 147
        CartoucheGallery.debug.dylib $s16CartoucheGallery0B5WatchC13startCounting33_243DA328B05649BB3665680E81747538LL2inySd_tFyyScMYccfU0_ + 199
        CartoucheGallery.debug.dylib $sIeg_IeyB_TR + 47
        libdispatch.dylib _dispatch_client_callout + 11
        libdispatch.dylib _dispatch_continuation_pop + 775
        libdispatch.dylib _dispatch_source_invoke + 1803
        libdispatch.dylib _dispatch_main_queue_drain + 643
        libdispatch.dylib _dispatch_main_queue_callback_4CF + 39
        CoreFoundation __CFRUNLOOP_IS_SERVICING_THE_MAIN_DISPATCH_QUEUE__ + 11
        CoreFoundation __CFRunLoopRun + 1895
        CoreFoundation _CFRunLoopRunSpecificWithOptions + 495
        GraphicsServices GSEventRunModal + 115
        UIKitCore UIApplicationMain + 123
        SwiftUI $s7SwiftUI17KitRendererCommon33_ACC2C5639A7D76F611E170E831FCA491LLys5NeverOyXlXpFAESpySpys4Int8VGSgGXEfU_ + 163
        SwiftUI $s7SwiftUI6runAppys5NeverOxAA0D0RzlF + 203
        SwiftUI $s7SwiftUI3AppPAAE4mainyyFZ + 147
        CartoucheGallery.debug.dylib $s16CartoucheGallery0aB3AppV5$mainyyFZ + 39
        CartoucheGallery.debug.dylib __debug_main_executable_dylib_entry_point + 11
        dyld dyld-internal + 19
        0x1012f9e80
        """#

    /// XCTest asking for a snapshot of the screen's elements, from the run
    /// loop, 1 December, 16:16Z; the frames gallery-main-thread.txt left
    /// out are left out.
    private static let answeringTheTests = #"""
        libsystem_kernel.dylib __open_nocancel + 8
        libsystem_kernel.dylib open$NOCANCEL + 71
        libsystem_c.dylib __opendir2 + 39
        CoreFoundation _CFIterateDirectory + 83
        CoreFoundation _CFBundleGetBundleVersionForURL + 375
        XCTAutomationSupport -[XCTElementSnapshotRequest(PlatformImplementation) accessibilitySnapshotOrError:] + 131
        XCTAutomationSupport __56-[XCTElementSnapshotRequest loadSnapshotAndReturnError:]_block_invoke_2 + 51
        XCTAutomationSupport __XCTPerformOnMainRunLoop_block_invoke + 367
        CoreFoundation __CFRUNLOOP_IS_CALLING_OUT_TO_A_BLOCK__ + 19
        CoreFoundation __CFRunLoopDoBlocks + 339
        CoreFoundation __CFRunLoopRun + 2295
        SwiftUI $s7SwiftUI3AppPAAE4mainyyFZ + 147
        CartoucheGallery.debug.dylib $s16CartoucheGallery0aB3AppV5$mainyyFZ + 39
        CartoucheGallery.debug.dylib __debug_main_executable_dylib_entry_point + 11
        """#
}
