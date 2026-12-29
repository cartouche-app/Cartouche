//
//  FirstFew.swift
//  BuilderKit
//
//  A list too long to show whole at once: its first few, and a line for the
//  others.
//

import Foundation

public enum FirstFew {
    /// How many of COUNT to show at first: MOST of them, or all of them when
    /// one more than MOST would be left. The line for the others, "Show the
    /// 1 others", took that one's room to say less.
    public static func shown(of count: Int, most: Int) -> Int {
        count <= most + 1 ? count : most
    }
}
