import Testing

@testable import DictationKit

@Test func gigaAMKeepsPausesAndUsesOnlyAnExplicitHint() throws {
    let voice = Array(repeating: Float(0.2), count: AudioClip.sampleRate)
    let gap = Array(repeating: Float.zero, count: AudioClip.sampleRate)
    let audio = try AudioClip(samples: voice + gap + voice)
    var settings = Preferences()
    settings.speech = .gigaam
    let first = SpeechRequest(settings)
    #expect(first.language == .automatic)
    #expect(first.decoderHint(segmentCount: 1) == nil)
    #expect(!settings.speech.supportsPauseDetection)
    for language in settings.speech.languages {
        settings.language = language
        let request = SpeechRequest(settings)
        #expect(request.language == (language == .keyboard ? .automatic : language))
        #expect(request.decoderHint(segmentCount: 1) == language.code)
        #expect(request.decoding == .continuous)
        #expect(try request.segments(for: audio).count == 1)
    }
    #expect(first.decoderHint(segmentCount: 1) == nil)
    settings.speech = .qwen17
    settings.language = .automatic
    #expect(settings.splitAtPauses)
    #expect(try SpeechRequest(settings).segments(for: audio).count == 2)
}

@Test(arguments: [SpeechEngine.gigaam, .gigaamDev, .gigaamDev10K])
func gigaAMProtectsShortContextAndKeepsEverySampleAcrossLongPauses(engine: SpeechEngine) throws {
    let rate = AudioClip.sampleRate
    let voice = Array(repeating: Float(0.1), count: 12 * rate)
    let silence = Array(repeating: Float.zero, count: rate)
    let oneWindow = try AudioClip(samples: voice + silence + voice)
    let twoWindows = try AudioClip(samples: oneWindow.samples + [0.1])
    var settings = Preferences()
    settings.speech = engine
    let choices: [SpeechLanguage] = [.automatic, .keyboard, .english, .russian]
    #expect(engine.languages == (engine == .gigaam ? choices : [.automatic]))
    #expect(!engine.supportsPauseDetection)
    for language in engine.languages {
        settings.language = language
        settings.splitAtPauses = language == .automatic
        let request = SpeechRequest(settings)
        #expect(request.decoding == .continuous)
        #expect(try request.segments(for: oneWindow).count == 1)
        let parts = try request.segments(for: twoWindows)
        #expect(parts.count == 2)
        #expect(parts.flatMap(\.samples) == twoWindows.samples)
        #expect(request.decoderHint(segmentCount: parts.count) == language.code)
    }
}

@Test func gigaAMUsesLongerQuietGapsOnlyWhenSilenceLeavesAnOversizedWindow() throws {
    var settings = Preferences()
    settings.speech = .gigaam
    let request = SpeechRequest(settings)
    let frame = AudioClip.sampleRate / 100
    let voice = Array(repeating: Float(0.1), count: 1_300 * frame)
    func gap(_ frames: Int, _ level: Float) -> [Float] { Array(repeating: level, count: frames * frame) }
    func count(_ samples: [Float]) throws -> Int {
        try request.segments(for: AudioClip(samples: samples)).count
    }
    #expect(try count(voice + gap(24, 0.00005) + voice) == 1)
    #expect(try count(voice + gap(25, 0.00005) + voice) == 2)
    #expect(try count(voice + gap(39, 0.0005) + voice) == 1)
    #expect(try count(voice + gap(40, 0.0005) + voice) == 2)
    #expect(try count(voice + gap(50, 0.002) + voice) == 1)
    let short = Array(voice.prefix(200 * frame))
    let intact = short + gap(50, 0.0005) + short
    let long = voice + gap(50, 0.0005) + voice
    let clip = try AudioClip(samples: intact + gap(25, 0) + long)
    let parts = try request.segments(for: clip)
    #expect(parts.count == 3)
    #expect(parts.first?.samples.count == intact.count + 25 * frame / 2)
    #expect(parts.flatMap(\.samples) == clip.samples)
}

@Test func gigaAMDoesNotSendBreathsOrBackgroundAloneToTheDecoder() throws {
    var settings = Preferences()
    settings.speech = .gigaam
    let request = SpeechRequest(settings)
    let rate = AudioClip.sampleRate
    let voice = Array(repeating: Float(0.1), count: 26 * rate)
    let gap = Array(repeating: Float.zero, count: rate)
    let background = Array(repeating: Float(0.0005), count: rate)
    let breath = Array(voice.prefix(rate / 4))
    for samples in [
        voice, background + gap + voice, voice + gap + background, breath + gap + voice, voice + gap + breath
    ] {
        let clip = try AudioClip(samples: samples)
        #expect(try request.segments(for: clip).count == 1)
    }
    var soft = background
    soft[rate / 2] = 0.002
    let clip = try AudioClip(samples: soft + gap + voice)
    #expect(try request.segments(for: clip).count == 2)
}

@Test func splitOnlyBetweenSubstantialPhrasesAndKeepAllSamples() throws {
    let voiced = Array(repeating: Float(0.35), count: 12_800)
    let quiet = Array(repeating: Float(0), count: 4_000)
    let mixed = try AudioClip(samples: quiet + voiced + quiet + voiced + quiet)
    let phrases = try mixed.phrases()
    #expect(phrases.count == 2)
    #expect(phrases.flatMap(\.samples) == mixed.samples)
    let shortPause = try AudioClip(samples: voiced + quiet.prefix(320) + voiced)
    #expect(try shortPause.phrases().count == 1)
    let briefWord = try AudioClip(samples: voiced + quiet + voiced.prefix(640))
    #expect(try briefWord.phrases().count == 1)
}

@Test func quietSpeechStaysInContextAndDeepPausesSeparatePhrases() throws {
    let speech = Array(repeating: Float(0.1), count: AudioClip.sampleRate)
    let soft = Array(repeating: Float(0.002), count: 1_920)
    let silence = Array(repeating: Float.zero, count: 1_600)
    let longer = Array(repeating: Float(0.002), count: 6_400)
    let phrase = try AudioClip(samples: speech + soft + speech)
    #expect(try phrase.phrases().count == 1)
    let deep = try AudioClip(samples: speech + silence + speech)
    #expect(try deep.phrases().count == 2)
    let paused = try AudioClip(samples: speech + longer + speech)
    #expect(try paused.phrases().count == 2)
    let breath = Array(repeating: Float(0.12), count: 320)
    let broken = try AudioClip(samples: speech + silence + breath + longer + speech)
    let parts = try broken.phrases()
    #expect(parts.count == 2)
    #expect(parts.flatMap(\.samples) == broken.samples)
}

@Test func defaultDecoderKeepsShortSoftGapsInsideSentences() throws {
    let voice = Array(repeating: Float(0.1), count: AudioClip.sampleRate)
    func clip(_ frames: Int, rms: Float) throws -> AudioClip {
        let gap = Array(repeating: rms, count: frames * AudioClip.sampleRate / 100)
        return try AudioClip(samples: voice + gap + voice)
    }
    var settings = Preferences()
    let request = SpeechRequest(settings)
    let breath = try clip(40, rms: 0.002)
    #expect(try request.segments(for: breath).count == 1)
    #expect(try request.segments(for: clip(59, rms: 0.002)).count == 1)
    #expect(try request.segments(for: clip(60, rms: 0.002)).count == 2)
    #expect(try request.segments(for: clip(8, rms: 0.00005)).count == 1)
    #expect(try request.segments(for: clip(7, rms: 0.00002)).count == 1)
    let silence = try clip(8, rms: 0.00002)
    let parts = try request.segments(for: silence)
    #expect(parts.count == 2)
    #expect(parts.flatMap(\.samples) == silence.samples)
    settings.splitAtPauses = false
    #expect(try SpeechRequest(settings).segments(for: silence).count == 1)
    settings.splitAtPauses = true
    settings.language = .english
    #expect(try SpeechRequest(settings).segments(for: silence).count == 1)
    settings.language = .automatic
    for engine in [SpeechEngine.qwen06, .parakeet, .whisper] {
        settings.speech = engine
        #expect(try SpeechRequest(settings).segments(for: breath).count == 2)
    }
}

@Test func bilingualBiasIsLimitedToAnIntactAutomaticQwenUtterance() {
    var prefs = Preferences()
    let bilingual = SpeechRequest(prefs)
    #expect(bilingual.decoderHint(segmentCount: 1) == "Mixed")
    #expect(bilingual.decoderHint(segmentCount: 2) == nil)
    prefs.splitAtPauses = false
    #expect(SpeechRequest(prefs).decoderHint(segmentCount: 1) == nil)
    prefs.splitAtPauses = true
    prefs.language = .russian
    #expect(SpeechRequest(prefs).decoderHint(segmentCount: 1) == "ru")
    prefs.language = .english
    #expect(SpeechRequest(prefs).decoderHint(segmentCount: 1) == "en")
    prefs.language = .automatic
    for engine in [SpeechEngine.qwen06, .whisper, .parakeet] {
        prefs.speech = engine
        #expect(SpeechRequest(prefs).decoderHint(segmentCount: 1) == nil)
    }
    #expect(bilingual.decoderHint(segmentCount: 1) == "Mixed")
}
