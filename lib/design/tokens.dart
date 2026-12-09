import 'package:flutter/material.dart';

// =====================================================================
//  Shavix 5.1 design tokens (blueprint §2). Every colour / size of the
//  space look lives here – pages never hard-code them.
// =====================================================================

class SxColor {
  static const ink = Color(0xFFF1F0FF);
  static const soft = Color(0xFFB9B8D8);
  static const faint = Color(0x80B9B8D8);
  static const gold = Color(0xFFFFC85A);
  static const goldSoft = Color(0xFFE9C27A);
  static const goldDeep = Color(0xFFB8862E);
  static const goldInk = Color(0xFF1A1206);
  static const sky = Color(0xFF7FA6FF);
  static const blueHelix = Color(0xFF7FC8FF);
  static const live = Color(0xFF7DFFB0);
  static const danger = Color(0xFFFF5D6C);
  static const space0 = Color(0xFF020309);
  static const space1 = Color(0xFF070B22);
  static const glassFill = Color(0x8C0E1220);
  static const glassStrong = Color(0xD90A0C1C);
  static const glassWarm = Color(0x8C2A1E18);
  static const glassLine = Color(0x24FFFFFF);
  static const glassHi = Color(0x14FFFFFF);

  /// Glass tinted with the accent of a world.
  static Color tint(Color glow, {bool warm = false}) => Color.lerp(warm ? glassWarm : glassFill, glow, 0.08)!;
}

class SxText {
  static const _f = 'AppFont';
  static const display = TextStyle(fontFamily: _f, fontSize: 30, height: 1.15, fontWeight: FontWeight.w700, color: SxColor.ink);
  static const title = TextStyle(fontFamily: _f, fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, color: SxColor.ink);
  static const brand = TextStyle(fontFamily: _f, fontSize: 20, height: 1.0, letterSpacing: 0.5, fontWeight: FontWeight.w700, color: SxColor.ink);
  static const heading = TextStyle(fontFamily: _f, fontSize: 17, height: 1.3, fontWeight: FontWeight.w700, color: SxColor.ink);
  static const body = TextStyle(fontFamily: _f, fontSize: 14, height: 1.6, fontWeight: FontWeight.w400, color: SxColor.ink);
  static const label = TextStyle(fontFamily: _f, fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w500, color: SxColor.ink);
  static const caption = TextStyle(fontFamily: _f, fontSize: 11, height: 1.3, fontWeight: FontWeight.w400, color: SxColor.soft);
  static const micro = TextStyle(fontFamily: _f, fontSize: 9.5, height: 1.2, fontWeight: FontWeight.w600, color: SxColor.soft);
  static const planetEn = TextStyle(fontFamily: _f, fontSize: 15, height: 1.0, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: SxColor.ink);
}

class SxRadius {
  static const pill = 999.0;
  static const small = 14.0;
  static const card = 18.0;
  static const sheet = 28.0;
  static const nav = 26.0;
  static const pop = 20.0;
}

class SxMotion {
  static const tap = Duration(milliseconds: 120);
  static const quick = Duration(milliseconds: 220);
  static const move = Duration(milliseconds: 420);
  static const cinematic = Duration(milliseconds: 1400);
  static const descent = Duration(milliseconds: 3200);
}

const kSxShadow = [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))];
List<BoxShadow> sxGlow(Color glow) => [BoxShadow(color: glow.withAlpha(110), blurRadius: 22, spreadRadius: -2)];

/// Persian digits.
String faNum(Object n) {
  const d = '۰۱۲۳۴۵۶۷۸۹';
  final s = n.toString();
  final b = StringBuffer();
  for (final c in s.split('')) {
    final i = c.codeUnitAt(0) - 48;
    b.write(i >= 0 && i <= 9 ? d[i] : (c == ',' ? '٬' : c));
  }
  return b.toString();
}

/// 1250 → ۱٬۲۵۰
String faGroup(int n) {
  final s = n.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return faNum('${n < 0 ? '-' : ''}$out');
}
