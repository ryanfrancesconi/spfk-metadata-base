// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import AudioToolbox
import Foundation
import SPFKAudioBase
import Testing

@testable import SPFKMetadataBase

struct CAFInfoKeyTests {
    @Test func keysAreSpelledAsCoreAudioSpellsThem() {
        #expect(Set(CAFInfoKey.allCases.map(\.rawValue)) == [
            kAFInfoDictionary_Album, kAFInfoDictionary_ApproximateDurationInSeconds, kAFInfoDictionary_Artist,
            kAFInfoDictionary_ChannelLayout, kAFInfoDictionary_Comments, kAFInfoDictionary_Composer,
            kAFInfoDictionary_Copyright, kAFInfoDictionary_EncodingApplication, kAFInfoDictionary_Genre,
            kAFInfoDictionary_ISRC, kAFInfoDictionary_KeySignature, kAFInfoDictionary_Lyricist,
            kAFInfoDictionary_NominalBitRate, kAFInfoDictionary_RecordedDate, kAFInfoDictionary_SourceBitDepth,
            kAFInfoDictionary_SourceEncoder, kAFInfoDictionary_SubTitle, kAFInfoDictionary_Tempo,
            kAFInfoDictionary_TimeSignature, kAFInfoDictionary_Title, kAFInfoDictionary_TrackNumber,
            kAFInfoDictionary_Year,
        ])
    }

    /// Nothing hidden may show, and an application's `Title` is not Apple's `title`.
    @Test func infoReadsAsTagsAndFields() {
        let info = [
            "title": "Loop", "comments": "Note", "key signature": "Cm", "tempo": "110", "time signature": "4/4",
            "source bit depth": "I24", "encoding application": "Logic Pro", "approximate duration in seconds": "4.2",
            ".private": "hidden", "Title": "Other", "mood": "Dark", "Mood": "Bright",
        ]

        #expect(TagData(cafInfo: info) == TagData(
            tags: [.title: "Loop", .comment: "Note", .initialKey: "Cm", .bpm: "110", .timeSignature: "4/4"]
        ))
        #expect(RIFFInfoFields(cafInfo: info) == RIFFInfoFields(fields: ["Title": "Other", "mood": "Dark", "Mood": "Bright"]))
    }

    /// The WAV rule refuses a lowercase letter, which is nearly every CAF key.
    @Test func aCAFFieldIsEditableInLowercase() {
        #expect(RIFFInfoFields.isEditable(id: "Mood", in: .caf))
        #expect(!RIFFInfoFields.isEditable(id: "release date", in: .caf))
        #expect(!RIFFInfoFields.isEditable(id: "title", in: .caf))
        #expect(!RIFFInfoFields.isEditable(id: "source bit depth", in: .caf))
        #expect(!RIFFInfoFields.isEditable(id: "itrk", in: .wav))
    }

    @Test(arguments: [
        (["year": "2026"], "2026"),
        (["recorded date": "2026-12-29T13:59:02"], "2026-12-29T13:59:02"),
        (["year": "2026", "recorded date": "2026-12-29"], "2026-12-29"),
        // The year is when it was published.
        (["year": "2026", "recorded date": "1999-01-01"], "2026"),
    ])
    func theFullestDateOfTheYearIsRead(info: [String: String], date: String) {
        #expect(TagData(cafInfo: info).tags == [.date: date])
    }

    /// Both keys are always named, so the one a new date does not use cannot bring the old date back.
    @Test(arguments: [
        ("2026", "2026", ""),
        ("2026-12", "2026", "2026-12"),
        ("2026-12-29T13:59:02", "2026", "2026-12-29T13:59:02"),
        // No seconds is not a format the CAF spec has.
        ("2026-12-29T13:59", "2026", "2026-12-29"),
        ("circa 1970", "circa 1970", ""),
        (nil, "", ""),
    ] as [(String?, String, String)])
    func aDateIsWrittenToBothKeys(date: String?, year: String, recorded: String) {
        #expect(CAFInfoKey.values(forDate: date) == ["year": year, "recorded date": recorded])
    }
}
