//
//  DvcrLiveActivityLiveActivity.swift
//  DvcrLiveActivity
//
//  Live Activity — Dynamic Island avec logos, score 1|0, badge minute et ligne événement.
//

import ActivityKit
import SwiftUI
import WidgetKit

struct LiveActivitiesAppAttributes: ActivityAttributes, Identifiable {
  public typealias LiveDeliveryData = ContentState

  /// Doit rester aligné avec `ios/Runner/LiveActivitiesAppAttributes.swift`.
  public struct ContentState: Codable, Hashable {
    var appGroupId: String = ""
    var teamAName: String = ""
    var teamBName: String = ""
    var teamAScore: Int = 0
    var teamBScore: Int = 0
    var matchMinute: String = ""
    var lastEventLine: String = ""
    /// true = domicile (gauche), false = extérieur (droite).
    var lastEventIsHome: Bool = true
    var contentTick: Int = 0
    var chronoRunning: Bool = false
    var chronoBaseSeconds: Int = 0
    var chronoStartedAtMs: Int = 0
    var liveMinute: Int = 0
    var isHalftime: Bool = false
    var isExtraHalftime: Bool = false
    var isFulltime: Bool = false
    var isExtraFulltime: Bool = false
    var isExtraTimePlaying: Bool = false
    var lastEvent: String = ""

    enum CodingKeys: String, CodingKey {
      case appGroupId, teamAName, teamBName, teamAScore, teamBScore
      case matchMinute, lastEventLine, lastEventIsHome, contentTick
      case chronoRunning, chronoBaseSeconds, chronoStartedAtMs, liveMinute
      case isHalftime, isExtraHalftime, isFulltime, isExtraFulltime
      case isExtraTimePlaying, lastEvent
    }

    public init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      appGroupId = Self.decodeString(c, .appGroupId)
      teamAName = Self.decodeString(c, .teamAName)
      teamBName = Self.decodeString(c, .teamBName)
      teamAScore = Self.decodeInt(c, .teamAScore)
      teamBScore = Self.decodeInt(c, .teamBScore)
      matchMinute = Self.decodeString(c, .matchMinute)
      lastEventLine = Self.decodeString(c, .lastEventLine)
      lastEventIsHome = Self.decodeBool(c, .lastEventIsHome, default: true)
      contentTick = Self.decodeInt(c, .contentTick)
      chronoRunning = Self.decodeBool(c, .chronoRunning)
      chronoBaseSeconds = Self.decodeInt(c, .chronoBaseSeconds)
      chronoStartedAtMs = Self.decodeInt(c, .chronoStartedAtMs)
      liveMinute = Self.decodeInt(c, .liveMinute)
      isHalftime = Self.decodeBool(c, .isHalftime)
      isExtraHalftime = Self.decodeBool(c, .isExtraHalftime)
      isFulltime = Self.decodeBool(c, .isFulltime)
      isExtraFulltime = Self.decodeBool(c, .isExtraFulltime)
      isExtraTimePlaying = Self.decodeBool(c, .isExtraTimePlaying)
      lastEvent = Self.decodeString(c, .lastEvent)
    }

    private static func decodeString(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> String {
      if let s = try? c.decodeIfPresent(String.self, forKey: key) { return s }
      if let i = try? c.decodeIfPresent(Int.self, forKey: key) { return String(i) }
      return ""
    }

    private static func decodeInt(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Int {
      if let i = try? c.decodeIfPresent(Int.self, forKey: key) { return i }
      if let d = try? c.decodeIfPresent(Double.self, forKey: key) { return Int(d) }
      if let s = try? c.decodeIfPresent(String.self, forKey: key) { return Int(s) ?? 0 }
      return 0
    }

    private static func decodeBool(
      _ c: KeyedDecodingContainer<CodingKeys>,
      _ key: CodingKeys,
      default def: Bool = false
    ) -> Bool {
      if let b = try? c.decodeIfPresent(Bool.self, forKey: key) { return b }
      if let i = try? c.decodeIfPresent(Int.self, forKey: key) { return i != 0 }
      if let s = try? c.decodeIfPresent(String.self, forKey: key) {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t == "0" || t == "false" || t == "no" { return false }
        if t == "1" || t == "true" || t == "yes" { return true }
      }
      return def
    }

    func encode(to encoder: Encoder) throws {
      var c = encoder.container(keyedBy: CodingKeys.self)
      try c.encode(appGroupId, forKey: .appGroupId)
      try c.encode(teamAName, forKey: .teamAName)
      try c.encode(teamBName, forKey: .teamBName)
      try c.encode(teamAScore, forKey: .teamAScore)
      try c.encode(teamBScore, forKey: .teamBScore)
      try c.encode(matchMinute, forKey: .matchMinute)
      try c.encode(lastEventLine, forKey: .lastEventLine)
      try c.encode(lastEventIsHome, forKey: .lastEventIsHome)
      try c.encode(contentTick, forKey: .contentTick)
      try c.encode(chronoRunning, forKey: .chronoRunning)
      try c.encode(chronoBaseSeconds, forKey: .chronoBaseSeconds)
      try c.encode(chronoStartedAtMs, forKey: .chronoStartedAtMs)
      try c.encode(liveMinute, forKey: .liveMinute)
      try c.encode(isHalftime, forKey: .isHalftime)
      try c.encode(isExtraHalftime, forKey: .isExtraHalftime)
      try c.encode(isFulltime, forKey: .isFulltime)
      try c.encode(isExtraFulltime, forKey: .isExtraFulltime)
      try c.encode(isExtraTimePlaying, forKey: .isExtraTimePlaying)
      try c.encode(lastEvent, forKey: .lastEvent)
    }
  }

  var id = UUID()
}

extension LiveActivitiesAppAttributes {
  func prefixedKey(_ key: String) -> String {
    "\(id)_\(key)"
  }
}

private let sharedDefault = UserDefaults(suiteName: "group.fr.dvcr.app.liveactivities")!

/// Même famille que l’app (Google Fonts Barlow Condensed Black).
private enum DvcrFont {
  static func condensed(_ size: CGFloat) -> Font {
    .custom("BarlowCondensed-Black", size: size)
  }
}

// MARK: - Couleurs

private enum DvcrLiveColors {
  // Lock screen — même papier que l’app (ivoire, filet, encre).
  static let ivory        = Color(red: 244 / 255, green: 240 / 255, blue: 230 / 255)
  static let surface      = Color(red: 255 / 255, green: 253 / 255, blue: 248 / 255)
  static let hairline     = Color(red: 230 / 255, green: 224 / 255, blue: 209 / 255)
  static let border       = Color(red: 221 / 255, green: 214 / 255, blue: 198 / 255)
  static let ink          = Color(red: 10 / 255,  green: 28 / 255,  blue: 24 / 255)
  static let muted        = Color(red: 94 / 255,  green: 102 / 255, blue: 98 / 255)
  static let green        = Color(red: 10 / 255,  green: 68 / 255,  blue: 56 / 255)
  static let greenBright  = Color(red: 22 / 255,  green: 122 / 255, blue: 95 / 255)
  static let gold         = Color(red: 200 / 255, green: 164 / 255, blue: 54 / 255)
  /// Rouge du mot DIRECT sur la carte Accueil (`homeRed`).
  static let sedanRed     = Color(red: 186 / 255, green: 32 / 255, blue: 60 / 255)
  static let logoBg       = Color.white

  // Dynamic Island — fond système noir. Accents vert / or, pas de magenta.
  static let islandScore  = Color.white
  static let islandLabel  = Color.white.opacity(0.88)
  static let islandMuted  = Color.white.opacity(0.55)
  static let islandSep    = Color.white.opacity(0.22)

  static let background   = ivory
  static let score        = ink
  static let teamName     = ink
  static let label        = ink
  static let monogram     = green
  static let separator    = hairline
  static let goldDim      = gold.opacity(0.55)
  static let islandBg     = Color(red: 10 / 255, green: 10 / 255, blue: 12 / 255)
}

// MARK: - Payload

private struct LiveMatchPayload {
  let matchName: String
  let teamAName: String
  let teamAScore: Int
  let teamALogo: String
  let teamALogoDataKey: String   // clé UserDefaults pour les bytes PNG (fallback)
  let teamBName: String
  let teamBScore: Int
  let teamBLogo: String
  let teamBLogoDataKey: String   // clé UserDefaults pour les bytes PNG (fallback)
  let lastEventLine: String
  /// Domicile → gauche ; extérieur → droite.
  let lastEventIsHome: Bool

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    let state = context.state
    let useState = state.contentTick > 0

    func str(_ key: String, default def: String = "") -> String {
      sharedDefault.string(forKey: context.attributes.prefixedKey(key)) ?? def
    }
    func int(_ key: String) -> Int {
      let k = context.attributes.prefixedKey(key)
      guard let raw = sharedDefault.object(forKey: k) else { return 0 }
      if let n = raw as? NSNumber { return n.intValue }
      if let i = raw as? Int { return i }
      return sharedDefault.integer(forKey: k)
    }
    func bool(_ key: String, default def: Bool = true) -> Bool {
      let k = context.attributes.prefixedKey(key)
      guard let raw = sharedDefault.object(forKey: k) else { return def }
      if let b = raw as? Bool { return b }
      if let n = raw as? NSNumber { return n.intValue != 0 }
      if let s = raw as? String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t == "0" || t == "false" || t == "no" || t == "away" { return false }
        if t == "1" || t == "true" || t == "yes" || t == "home" { return true }
      }
      return def
    }

    matchName        = str("matchName", default: "Drapeau Vert Carton Rouge")
    // ContentState (push ActivityKit) prime sur App Group — logos restent en UserDefaults.
    teamAName        = useState && !state.teamAName.isEmpty ? state.teamAName : str("teamAName", default: "—")
    teamAScore       = useState ? state.teamAScore : int("teamAScore")
    teamALogo        = str("teamALogo")
    teamALogoDataKey = context.attributes.prefixedKey("teamALogoData")
    teamBName        = useState && !state.teamBName.isEmpty ? state.teamBName : str("teamBName", default: "—")
    teamBScore       = useState ? state.teamBScore : int("teamBScore")
    teamBLogo        = str("teamBLogo")
    teamBLogoDataKey = context.attributes.prefixedKey("teamBLogoData")
    let rawEvent: String
    if useState && !state.lastEventLine.isEmpty {
      rawEvent = state.lastEventLine
    } else {
      rawEvent = str("lastGoalLine").isEmpty ? str("lastEventLine") : str("lastGoalLine")
    }
    lastEventLine    = DvcrLiveFormat.compactEventLine(rawEvent)
    lastEventIsHome  = useState ? state.lastEventIsHome : bool("lastEventIsHome", default: true)
  }
}

// MARK: - Chrono

private struct DvcrChronoState {
  let isFulltime: Bool
  let isExtraFulltime: Bool
  let isHalftime: Bool
  let isExtraHalftime: Bool
  let isExtraTimePlaying: Bool
  let chronoRunning: Bool
  let chronoBaseSeconds: Int
  let chronoStartedAtMs: Int
  let liveMinute: Int
  let fallbackMinute: String

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    let state = context.state
    let useState = state.contentTick > 0

    func str(_ key: String, default def: String = "") -> String {
      sharedDefault.string(forKey: context.attributes.prefixedKey(key)) ?? def
    }
    func int(_ key: String) -> Int {
      let k = context.attributes.prefixedKey(key)
      guard let raw = sharedDefault.object(forKey: k) else { return 0 }
      if let n = raw as? NSNumber { return n.intValue }
      if let i = raw as? Int { return i }
      return sharedDefault.integer(forKey: k)
    }
    func bool(_ key: String) -> Bool {
      let k = context.attributes.prefixedKey(key)
      guard let raw = sharedDefault.object(forKey: k) else { return false }
      if let b = raw as? Bool { return b }
      if let n = raw as? NSNumber { return n.intValue != 0 }
      if let s = raw as? String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return t == "1" || t == "true" || t == "yes"
      }
      return sharedDefault.bool(forKey: k)
    }

    let lastEventPhase   = useState ? state.lastEvent : str("lastEvent")
    isFulltime           = (useState ? state.isFulltime : bool("isFulltime")) || lastEventPhase == "fulltime"
    isExtraFulltime      = (useState ? state.isExtraFulltime : bool("isExtraFulltime")) || lastEventPhase == "extra_fulltime"
    isHalftime           = (useState ? state.isHalftime : bool("isHalftime")) || lastEventPhase == "halftime"
    isExtraHalftime      = (useState ? state.isExtraHalftime : bool("isExtraHalftime")) || lastEventPhase == "extra_halftime"
    isExtraTimePlaying   = (useState ? state.isExtraTimePlaying : bool("isExtraTimePlaying")) || lastEventPhase == "extra_time"
    chronoRunning        = useState ? state.chronoRunning : bool("chronoRunning")
    chronoBaseSeconds    = useState ? state.chronoBaseSeconds : int("chronoBaseSeconds")
    chronoStartedAtMs    = useState ? state.chronoStartedAtMs : int("chronoStartedAtMs")
    liveMinute           = useState ? state.liveMinute : int("liveMinute")
    let minuteRaw: String
    if useState && !state.matchMinute.isEmpty {
      minuteRaw = state.matchMinute
    } else {
      minuteRaw = str("matchMinute").isEmpty ? str("teamAState") : str("matchMinute")
    }
    fallbackMinute       = minuteRaw.isEmpty ? "LIVE" : minuteRaw
  }

  var usesLiveClock: Bool {
    chronoRunning && !isFulltime && !isExtraFulltime && !isHalftime && !isExtraHalftime
  }

  func minuteLabel(at date: Date) -> String {
    if isFulltime { return "FIN" }
    if isExtraFulltime { return "FIN PROL." }
    if isHalftime { return "MI-TEMPS" }
    if isExtraHalftime { return "MT PROL." }
    let fb = fallbackMinute.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    if fb == "MI-TEMPS" || fb == "MT" || fb.contains("MI-TEMPS") { return "MI-TEMPS" }
    if fb.contains("MT PROL") { return "MT PROL." }
    if fb.hasPrefix("FIN PROL") { return "FIN PROL." }
    if fb == "FIN" || fb == "TERMINE" || fb == "TERMINÉ" || fb.hasPrefix("FIN") { return "FIN" }
    if !usesLiveClock && (fb == "MI-TEMPS" || fb == "FIN") { return fb }
    let seconds = usesLiveClock || isExtraTimePlaying ? elapsedSeconds(at: date) : 0
    if isExtraTimePlaying {
      if seconds > 0 { return "P\(seconds / 60)'" }
      if liveMinute > 0 { return "P\(liveMinute)'" }
      return "PROL."
    }
    if usesLiveClock {
      if seconds > 0 { return "\(seconds / 60)'" }
      if liveMinute > 0 { return "\(liveMinute)'" }
      if chronoRunning { return "0'" }
    } else if elapsedSeconds(at: date) > 0 && !isPhaseFallback(fb) {
      // Pause admin sans phase : minute figée OK. HT/FT déjà gérés plus haut.
      return "\(elapsedSeconds(at: date) / 60)'"
    }
    if chronoRunning { return "0'" }
    return fallbackMinute.isEmpty ? "LIVE" : fallbackMinute
  }

  private func isPhaseFallback(_ fb: String) -> Bool {
    let t = fb.uppercased()
    return t.contains("MI-TEMPS") || t.contains("FIN") || t.contains("PROL") || t == "MT"
  }

  private func elapsedSeconds(at date: Date) -> Int {
    if chronoRunning {
      if chronoStartedAtMs > 0 {
        let nowMs = Int(date.timeIntervalSince1970 * 1000)
        return chronoBaseSeconds + max(0, (nowMs - chronoStartedAtMs) / 1000)
      }
      if chronoBaseSeconds > 0 { return chronoBaseSeconds }
    }
    if chronoBaseSeconds > 0 { return chronoBaseSeconds }
    if liveMinute > 0 { return liveMinute * 60 }
    return 0
  }
}

// MARK: - Format

private enum DvcrLiveFormat {
  static func compactEventLine(_ raw: String) -> String {
    let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if line.isEmpty { return "" }
    if line.count <= 36 { return line }
    return String(line.prefix(34)) + "…"
  }

  static func teamInitials(_ name: String) -> String {
    let parts = name
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .split(whereSeparator: { $0.isWhitespace })
      .map(String.init)
      .filter { !$0.isEmpty }
    if parts.count >= 2 {
      return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
    }
    let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? "—" : String(t.prefix(2)).uppercased()
  }

  static func shortTeam(_ raw: String, max: Int = 12) -> String {
    let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { return "—" }
    if t.count <= max { return t }
    return String(t.prefix(max - 1)) + "…"
  }
}

// MARK: - Widget entry

@available(iOSApplicationExtension 16.1, *)
struct DvcrLiveActivityLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
      DvcrLiveLockScreenView(context: context)
        .activityBackgroundTint(DvcrLiveColors.ivory)
        .activitySystemActionForegroundColor(DvcrLiveColors.green)
    } dynamicIsland: { context in
      let p      = LiveMatchPayload(context: context)
      let chrono = DvcrChronoState(context: context)

      return DynamicIsland {
        // ── Expanded ─────────────────────────────────────────────────────
        DynamicIslandExpandedRegion(.leading) {
          DvcrIslandTeamBlock(
            name: p.teamAName,
            logoPath: p.teamALogo,
            side: .leading,
            dataKey: p.teamALogoDataKey
          )
        }
        DynamicIslandExpandedRegion(.trailing) {
          DvcrIslandTeamBlock(
            name: p.teamBName,
            logoPath: p.teamBLogo,
            side: .trailing,
            dataKey: p.teamBLogoDataKey
          )
        }
        DynamicIslandExpandedRegion(.center) {
          DvcrIslandScoreView(scoreA: p.teamAScore, scoreB: p.teamBScore)
        }
        DynamicIslandExpandedRegion(.bottom) {
          DvcrIslandEventBar(
            chrono: chrono,
            eventLine: p.lastEventLine,
            isHome: p.lastEventIsHome
          )
            .padding(.horizontal, 12)
            .padding(.top, 4)
        }

      // ── Compact ──────────────────────────────────────────────────────
      } compactLeading: {
        HStack(spacing: 4) {
          DvcrTeamLogo(name: p.teamAName, logoPath: p.teamALogo, size: 18, dataKey: p.teamALogoDataKey)
          Text("\(p.teamAScore)")
            .font(DvcrFont.condensed(16))
            .foregroundStyle(DvcrLiveColors.islandScore)
        }
        .padding(.leading, 3)
        .clipped()

      } compactTrailing: {
        TimelineView(.periodic(from: .now, by: 30.0)) { tl in
          let face = DvcrStatusFace(label: chrono.minuteLabel(at: tl.date))
          HStack(spacing: 4) {
            Text(face.compact)
              .font(DvcrFont.condensed(13))
              .foregroundStyle(DvcrLiveColors.gold)
              .lineLimit(1)
            Text("\(p.teamBScore)")
              .font(DvcrFont.condensed(16))
              .foregroundStyle(DvcrLiveColors.islandScore)
            DvcrTeamLogo(name: p.teamBName, logoPath: p.teamBLogo, size: 18, dataKey: p.teamBLogoDataKey)
          }
          .padding(.trailing, 3)
        }
        .clipped()

      // ── Minimal ──────────────────────────────────────────────────────
      } minimal: {
        Text("\(p.teamAScore)-\(p.teamBScore)")
          .font(DvcrFont.condensed(12))
          .foregroundStyle(DvcrLiveColors.islandScore)
      }
      .widgetURL(URL(string: "dvcr://live"))
      .keylineTint(DvcrLiveColors.green)
    }
  }
}

// MARK: - Lock screen — même ADN que la carte Accueil

@available(iOSApplicationExtension 16.1, *)
private struct DvcrLiveLockScreenView: View {
  let context: ActivityViewContext<LiveActivitiesAppAttributes>

  var body: some View {
    let p = LiveMatchPayload(context: context)
    let chrono = DvcrChronoState(context: context)
    let tick = context.state.contentTick > 0
      ? context.state.contentTick
      : sharedDefault.integer(forKey: context.attributes.prefixedKey("contentTick"))

    VStack(alignment: .leading, spacing: 0) {
      if chrono.usesLiveClock {
        TimelineView(.periodic(from: .now, by: 1.0)) { tl in
          card(p: p, label: chrono.minuteLabel(at: tl.date))
        }
      } else {
        card(p: p, label: chrono.minuteLabel(at: .now))
      }
    }
    .background(DvcrLiveColors.background)
    .id(tick)
  }

  private func card(p: LiveMatchPayload, label: String) -> some View {
    let face = DvcrStatusFace(label: label)
    return VStack(spacing: 8) {
      HStack(alignment: .center, spacing: 8) {
        teamColumn(name: p.teamAName, logo: p.teamALogo, dataKey: p.teamALogoDataKey)
        VStack(spacing: 4) {
          Text("\(p.teamAScore) – \(p.teamBScore)")
            .font(DvcrFont.condensed(36))
            .foregroundStyle(DvcrLiveColors.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
          HStack(spacing: 6) {
            Text(face.word)
              .font(DvcrFont.condensed(12))
              .foregroundStyle(face.pillInk)
              .padding(.horizontal, 7)
              .padding(.vertical, 2)
              .background(Capsule().fill(face.pill))
            if !face.minute.isEmpty {
              Text(face.minute)
                .font(DvcrFont.condensed(16))
                .foregroundStyle(DvcrLiveColors.ink)
            }
          }
        }
        .frame(minWidth: 88)
        teamColumn(name: p.teamBName, logo: p.teamBLogo, dataKey: p.teamBLogoDataKey)
      }
      if !p.lastEventLine.isEmpty {
        Text(p.lastEventLine)
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(DvcrLiveColors.muted)
          .lineLimit(1)
          .frame(maxWidth: .infinity, alignment: .center)
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 12)
  }

  private func teamColumn(name: String, logo: String, dataKey: String) -> some View {
    VStack(spacing: 4) {
      DvcrTeamLogo(name: name, logoPath: logo, size: 40, dataKey: dataKey)
      Text(DvcrLiveFormat.shortTeam(name, max: 11).uppercased())
        .font(DvcrFont.condensed(13))
        .foregroundStyle(DvcrLiveColors.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity)
  }
}

/// Pastille LIVE (vert Sedan) + minute, comme les cartes sport (ESPN / Sofascore).
private struct DvcrStatusFace {
  let word: String
  let minute: String
  let pill: Color
  let pillInk: Color
  /// Texte court pour le Dynamic Island compact.
  let compact: String

  init(label: String) {
    let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
    let upper = trimmed.uppercased()
    let isFin = upper == "FIN" || upper.hasPrefix("FIN")
    let isPause = upper.contains("MI-TEMPS") || upper == "MT" || upper.contains("MT PROL")
    let isProlWord = upper == "PROL." || upper == "PROL"
    let isPre = trimmed.isEmpty || upper == "LIVE" || upper == "DIRECT"
    if isFin {
      word = trimmed
      minute = ""
      pill = DvcrLiveColors.green
      pillInk = .white
      compact = upper.hasPrefix("FIN PROL") ? "FP" : "FIN"
    } else if isPause {
      word = trimmed
      minute = ""
      pill = DvcrLiveColors.gold
      pillInk = DvcrLiveColors.ink
      compact = upper.contains("MT PROL") ? "MTP" : "MT"
    } else if isProlWord {
      word = "PROL."
      minute = ""
      pill = DvcrLiveColors.green
      pillInk = .white
      compact = "PROL"
    } else if isPre {
      word = "LIVE"
      minute = ""
      pill = DvcrLiveColors.green
      pillInk = .white
      compact = "LIVE"
    } else {
      word = "LIVE"
      minute = trimmed
      pill = DvcrLiveColors.green
      pillInk = .white
      compact = trimmed
    }
  }
}

// MARK: - Dynamic Island expanded components

/// Bloc équipe — logo circulaire + nom, côté leading ou trailing.
@available(iOSApplicationExtension 16.1, *)
private struct DvcrIslandTeamBlock: View {
  enum Side { case leading, trailing }
  let name: String
  let logoPath: String
  let side: Side
  var dataKey: String? = nil

  var body: some View {
    VStack(spacing: 4) {
      DvcrTeamLogo(name: name, logoPath: logoPath, size: 36, circular: true, dataKey: dataKey)
      Text(DvcrLiveFormat.shortTeam(name, max: 10))
        .font(DvcrFont.condensed(12))
        .foregroundStyle(DvcrLiveColors.islandLabel)
        .lineLimit(2)
        .multilineTextAlignment(side == .leading ? .leading : .trailing)
        .minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, alignment: side == .leading ? .leading : .trailing)
    .padding(.leading, side == .leading ? 6 : 2)
    .padding(.trailing, side == .trailing ? 6 : 2)
    .clipped()
  }
}

/// Score style `1 | 0` pour le Dynamic Island expanded.
@available(iOSApplicationExtension 16.1, *)
private struct DvcrIslandScoreView: View {
  let scoreA: Int
  let scoreB: Int

  var body: some View {
    HStack(spacing: 0) {
      Text("\(scoreA)")
        .font(DvcrFont.condensed(34))
        .foregroundStyle(DvcrLiveColors.islandScore)
        .frame(minWidth: 28, alignment: .trailing)

      Rectangle()
        .fill(DvcrLiveColors.islandSep)
        .frame(width: 1.5, height: 28)
        .padding(.horizontal, 10)

      Text("\(scoreB)")
        .font(DvcrFont.condensed(34))
        .foregroundStyle(DvcrLiveColors.islandScore)
        .frame(minWidth: 28, alignment: .leading)
    }
  }
}

/// Barre événement expanded — minute en capsule + ligne fait de jeu (rien si pas d'événement).
/// Alignée à gauche (domicile) ou à droite (extérieur).
@available(iOSApplicationExtension 16.1, *)
private struct DvcrIslandEventBar: View {
  let chrono: DvcrChronoState
  let eventLine: String
  var isHome: Bool = true

  var body: some View {
    Group {
      if chrono.usesLiveClock {
        TimelineView(.periodic(from: .now, by: 1.0)) { tl in
          bar(minuteLabel: chrono.minuteLabel(at: tl.date))
        }
      } else {
        bar(minuteLabel: chrono.minuteLabel(at: .now))
      }
    }
    .frame(maxWidth: .infinity)
  }

  private func bar(minuteLabel: String) -> some View {
    let face = DvcrStatusFace(label: minuteLabel)
    return HStack(spacing: 6) {
      Text(face.word)
        .font(DvcrFont.condensed(12))
        .foregroundStyle(face.pillInk)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(Capsule().fill(face.pill))
      if !face.minute.isEmpty {
        Text(face.minute)
          .font(DvcrFont.condensed(14))
          .foregroundStyle(DvcrLiveColors.islandScore)
      }
      if !eventLine.isEmpty {
        Text(eventLine)
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(DvcrLiveColors.islandLabel)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
      }
      Spacer(minLength: 0)
    }
  }
}

// MARK: - Lock screen components

/// Score pill lock screen — `1 • 0` avec fond teinté.
@available(iOSApplicationExtension 16.1, *)
private struct DvcrHomeScorePill: View {
  let scoreA: Int
  let scoreB: Int

  var body: some View {
    HStack(spacing: 7) {
      Text("\(scoreA)")
      Text("•")
        .foregroundStyle(Color.white.opacity(0.72))
        .font(.system(size: 20, weight: .bold))
      Text("\(scoreB)")
    }
    .font(.system(size: 24, weight: .bold, design: .rounded))
    .foregroundStyle(DvcrLiveColors.score)
    .padding(.horizontal, 11)
    .padding(.vertical, 6)
    .background(
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .fill(DvcrLiveColors.gold.opacity(0.28))
        .overlay(
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(DvcrLiveColors.gold.opacity(0.7), lineWidth: 1.2)
        )
    )
    .shadow(color: DvcrLiveColors.gold.opacity(0.22), radius: 6, y: 2)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct DvcrHomeTeamColumn: View {
  let name: String
  let logoPath: String
  let size: CGFloat
  var dataKey: String? = nil

  var body: some View {
    VStack(spacing: 6) {
      DvcrTeamLogo(name: name, logoPath: logoPath, size: size, circular: true, dataKey: dataKey)
      Text(DvcrLiveFormat.shortTeam(name))
        .font(.system(size: 8, weight: .bold, design: .rounded))
        .foregroundStyle(DvcrLiveColors.teamName)
        .lineLimit(2)
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.75)
    }
  }
}

/// Barre événement lock screen — domicile à gauche, extérieur à droite.
@available(iOSApplicationExtension 16.1, *)
private struct DvcrLockEventBar: View {
  let chrono: DvcrChronoState
  let eventLine: String
  var isHome: Bool = true

  var body: some View {
    Group {
      if !eventLine.isEmpty {
        HStack(spacing: 0) {
          if !isHome { Spacer(minLength: 0) }
          Text(eventLine)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(DvcrLiveColors.label)
            .lineLimit(1)
            .multilineTextAlignment(isHome ? .leading : .trailing)
          if isHome { Spacer(minLength: 0) }
        }
      } else {
        // Rien quand pas de fait de jeu
        Color.clear.frame(height: 1)
      }
    }
  }
}

// MARK: - Logo équipe

@available(iOSApplicationExtension 16.1, *)
private struct DvcrTeamLogo: View {
  let name: String
  let logoPath: String
  let size: CGFloat
  var circular: Bool = true
  var dataKey: String? = nil

  private var sedan: Bool {
    let u = name.uppercased()
    return u.contains("SEDAN") || u.contains("CSSA") || u.contains("ARDENNES")
  }

  private var cornerRadius: CGFloat { circular ? size / 2 : 4 }

  var body: some View {
    Group {
      if let image = DvcrLiveImage.loadLogo(from: logoPath, dataKey: dataKey) {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
          .padding(size * 0.12)
      } else {
        Text(sedan ? "CSSA" : DvcrLiveFormat.teamInitials(name))
          .font(DvcrFont.condensed(size * (sedan ? 0.34 : 0.38)))
          .foregroundStyle(sedan ? DvcrLiveColors.green : DvcrLiveColors.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.5)
      }
    }
    .frame(width: size, height: size)
    .background(DvcrLiveColors.logoBg)
    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .stroke(sedan ? DvcrLiveColors.green : DvcrLiveColors.border, lineWidth: sedan ? 2 : 1)
    )
  }
}

private enum DvcrLiveImage {
  /// Charge le logo d'une équipe.
  /// Stratégie (ordre de priorité) :
  ///  1. UIImage(contentsOfFile: path) — fichier écrit par writeLogoFile
  ///  2. UIImage(data:) depuis les bytes stockés dans UserDefaults sous logoKey+"Data"
  /// Les deux clés sont synchronisées par writeLogoFile avant la render du widget.
  static func loadLogo(
    from path: String,
    dataKey: String? = nil
  ) -> UIImage? {
    let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty, let image = UIImage(contentsOfFile: trimmed),
       image.size.width >= 1 && image.size.height >= 1 {
      return image
    }
    if let key = dataKey,
       let data = sharedDefault.data(forKey: key),
       let image = UIImage(data: data),
       image.size.width >= 1 && image.size.height >= 1 {
      return image
    }
    return nil
  }
}
