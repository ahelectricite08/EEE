import 'package:dvcr/features/community/domain/tribune_hub.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/screens/matches/matches_helpers.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bandeau score collé sous le header du salon. Un tap : fiche ou direct.
class TribuneChatStripBar extends StatelessWidget {
  final TribuneChatStrip strip;
  final VoidCallback? onTap;

  const TribuneChatStripBar({
    super.key,
    required this.strip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final emission = strip.phase == TribuneChatStripPhase.emission;
    return Material(
      color: const Color(0xFFFFFDF8),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE6E0D1))),
          ),
          child: SizedBox(
            height: 36,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (emission)
                  const Icon(Icons.mic_rounded, size: 18, color: homeGreen)
                else
                  _crest(strip.logo1, strip.team1),
                const SizedBox(width: 8),
                if (emission)
                  Expanded(child: _line(strip.title, homeInk))
                else ...[
                  Flexible(child: _line(_short(strip.team1), homeInk)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      strip.hasScore
                          ? '${strip.scoreHome} – ${strip.scoreAway}'
                          : 'vs',
                      style: _mark(
                        strip.hasScore ? 20 : 14,
                        strip.hasScore ? homeInk : homeMutedText,
                      ),
                    ),
                  ),
                  Flexible(
                    child: _line(_short(strip.team2), homeInk, end: true),
                  ),
                  const SizedBox(width: 8),
                  _crest(strip.logo2, strip.team2),
                ],
                const SizedBox(width: 8),
                Text(
                  strip.statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _mark(
                    13,
                    strip.phase == TribuneChatStripPhase.live ||
                            strip.phase == TribuneChatStripPhase.emission
                        ? homeGreenBright
                        : homeMutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _slot = 26.0;

  static Widget _crest(String? url, String team) {
    return SizedBox(
      width: _slot,
      height: _slot,
      child: Center(
        child: DvcrClubCrest(url: url, teamName: team, size: _slot),
      ),
    );
  }

  static TextStyle _mark(double size, Color color) => GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: 1,
        color: color,
      );

  static Widget _line(String text, Color color, {bool end = false}) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: end ? TextAlign.end : TextAlign.start,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1,
        color: color,
      ),
    );
  }

  static String _short(String name) {
    final t = name.trim();
    if (t.isEmpty) return '—';
    if (isSedanTeam(t)) return 'CSSA';
    return t;
  }
}
