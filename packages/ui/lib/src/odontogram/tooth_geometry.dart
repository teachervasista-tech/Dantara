import 'dart:ui';

import 'package:dantara_core/dantara_core.dart';

/// Which side of the drawn tooth square a surface occupies, as seen by the viewer.
enum Side { top, bottom, left, right, center }

/// Maps a surface to its side in the chart. Viewer's left is the patient's right.
/// Upper teeth: buccal faces up (outside of the arch); lower teeth: buccal faces down.
/// Mesial faces the midline.
Side sideOf(Tooth tooth, ToothSurface s) {
  final upper = tooth.arch == Arch.upper;
  return switch (s) {
    ToothSurface.occlusal => Side.center,
    ToothSurface.buccal => upper ? Side.top : Side.bottom,
    ToothSurface.lingual => upper ? Side.bottom : Side.top,
    ToothSurface.mesial => tooth.isPatientRight ? Side.right : Side.left,
    ToothSurface.distal => tooth.isPatientRight ? Side.left : Side.right,
  };
}

ToothSurface surfaceForSide(Tooth tooth, Side side) =>
    ToothSurface.values.firstWhere((s) => sideOf(tooth, s) == side);

/// Fraction of the square taken by the inner (occlusal) square.
const double innerFraction = 0.4;

/// Hit-tests a point inside a tooth square of [size].
ToothSurface surfaceAt(Tooth tooth, Offset p, Size size) {
  final cx = size.width / 2, cy = size.height / 2;
  final dx = (p.dx - cx) / size.width, dy = (p.dy - cy) / size.height;
  if (dx.abs() <= innerFraction / 2 && dy.abs() <= innerFraction / 2) {
    return surfaceForSide(tooth, Side.center);
  }
  final Side side;
  if (dx.abs() > dy.abs()) {
    side = dx < 0 ? Side.left : Side.right;
  } else {
    side = dy < 0 ? Side.top : Side.bottom;
  }
  return surfaceForSide(tooth, side);
}

/// The polygon for a side in a square of [size] (trapezoids around a center square).
Path sidePath(Side side, Size size) {
  final w = size.width, h = size.height;
  final i0 = (1 - innerFraction) / 2, i1 = 1 - i0;
  final tl = Offset.zero, tr = Offset(w, 0), br = Offset(w, h), bl = Offset(0, h);
  final itl = Offset(w * i0, h * i0), itr = Offset(w * i1, h * i0);
  final ibr = Offset(w * i1, h * i1), ibl = Offset(w * i0, h * i1);
  List<Offset> pts = switch (side) {
    Side.top => [tl, tr, itr, itl],
    Side.bottom => [bl, br, ibr, ibl],
    Side.left => [tl, itl, ibl, bl],
    Side.right => [tr, itr, ibr, br],
    Side.center => [itl, itr, ibr, ibl],
  };
  return Path()..addPolygon(pts, true);
}
