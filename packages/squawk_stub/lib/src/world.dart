import 'dart:math' as math;
import 'dart:typed_data';

const double degree = math.pi / 180;

const double metresPerUnit = 1;

double headingOfXZ(double x, double z) => 0;

final class Weather {
  const Weather({this.windFrom = 0, this.windKnots = 0, this.windVariable = false, this.raw = ''});

  final double windFrom;
  final double windKnots;
  final bool windVariable;
  final String raw;
}

Weather parseReport(String text) => Weather(raw: text.trim());

class Strip {
  const Strip({
    required this.name,
    required this.ax,
    required this.ay,
    required this.bx,
    required this.by,
    required this.width,
    required this.elevation,
  });

  final String name;
  final double ax, ay, bx, by, width, elevation;
}

class StripEnd {
  StripEnd(this.strip, this.name, this.first, this.x, this.z, this.dx, this.dz);

  final Strip strip;
  final String name;
  final bool first;
  final double x, z, dx, dz;
}

List<StripEnd> stripEnds(List<Strip> strips) => const [];

StripEnd? fastStripEnd(World world, Weather weather) => null;

class Pad {
  const Pad(this.mapX, this.mapZ);

  final double mapX, mapZ;
}

const padH = Pad(0, 0);

class WorldBuilding {
  const WorldBuilding({required this.ring, required this.height, required this.territory});

  final Int32List ring;
  final int height;
  final String territory;
}

class World {
  World({this.strips = const [], this.buildings = const []});

  final List<Strip> strips;
  final List<WorldBuilding> buildings;
}

World readWorld(Uint8List file) => throw UnsupportedError('Not available in this build');

final class SiteBlock {
  const SiteBlock(this.x, this.z, this.angle, this.halfLength, this.halfWidth, this.base, this.top, {this.vault = 0});

  final double x, z, angle, halfLength, halfWidth, base, top, vault;
}

const vaultSegments = 6;

(double, double) vaultPoint(int k) => (0, 0);

final class SiteSlab {
  const SiteSlab(this.ring, this.base, this.top, {this.hall});

  final List<double> ring;
  final double base, top;
  final SiteBlock? hall;
}

class LaneSegment {
  const LaneSegment(this.x0, this.z0, this.x1, this.z1, {this.width = 10});

  final double x0, z0, x1, z1, width;
}

final class SiteGround {
  const SiteGround({
    required this.strips,
    required this.lanes,
    required this.padLink,
    required this.yard,
    required this.pads,
    required this.stands,
    required this.fence,
    required this.cars,
    this.stripLines = const [],
    this.stripMarks = const [],
    this.cabs = const [],
    this.carPaints = const [],
    this.carGlass = const [],
  });

  final List<Strip> strips;
  final List<LaneSegment> lanes, stands, stripLines, stripMarks;
  final List<(double, double)> padLink;
  final List<double> yard, fence, carGlass;
  final List<List<double>> pads, carPaints;
  final List<SiteBlock> cars, cabs;
}

SiteGround? siteGround(World world) => null;

final class SitePlan {
  const SitePlan({required this.mast, required this.terminal, required this.pads});

  final List<SiteBlock> mast, pads;
  final SiteSlab? terminal;
}

SitePlan? sitePlan(World world) => null;

({List<List<(double, double)>> inbound, List<List<(double, double)>> outbound}) terminalLaneRoutes(World world) =>
    (inbound: const [], outbound: const []);

bool isSiteBuilding(World world, WorldBuilding b) => false;

class ConflictSite {
  const ConflictSite(this.x, this.y, this.z, this.size);

  final double x, y, z, size;
}

List<ConflictSite> conflictSites(World world, Set<String> atWar) => const [];

class FactionEmblem {
  const FactionEmblem({required this.pixels, required this.width, required this.height});

  final Uint8List pixels;
  final int width, height;
}

class FactionView {
  const FactionView({this.colors = const {}, this.mine = const {}, this.atWar = const {}, this.emblem});

  final Map<String, int> colors;
  final Set<String> mine;
  final Set<String> atWar;
  final FactionEmblem? emblem;
}

class MapOverlay {
  const MapOverlay({
    required this.pixels,
    required this.width,
    required this.height,
    required this.x0,
    required this.z0,
    required this.x1,
    required this.z1,
  });

  final Uint8List pixels;
  final int width, height;
  final double x0, z0, x1, z1;
}

MapOverlay roofTint(World world, FactionView view) => throw UnsupportedError('Not available in this build');
