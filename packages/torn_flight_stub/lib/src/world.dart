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

Weather parseMetar(String text) => Weather(raw: text.trim());

class Runway {
  const Runway({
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

class RunwayEnd {
  RunwayEnd(this.runway, this.name, this.first, this.x, this.z, this.dx, this.dz);

  final Runway runway;
  final String name;
  final bool first;
  final double x, z, dx, dz;
}

List<RunwayEnd> runwayEnds(List<Runway> runways) => const [];

RunwayEnd? jetRunwayEnd(World world, Weather weather) => null;

class Helipad {
  const Helipad(this.mapX, this.mapZ);

  final double mapX, mapZ;
}

const hangarH = Helipad(0, 0);

class WorldBuilding {
  const WorldBuilding({required this.ring, required this.height, required this.territory});

  final Int32List ring;
  final int height;
  final String territory;
}

class World {
  World({this.runways = const [], this.buildings = const []});

  final List<Runway> runways;
  final List<WorldBuilding> buildings;
}

World readWorld(Uint8List file) => throw UnsupportedError('No flight game in this build');

final class AirportBlock {
  const AirportBlock(
    this.x,
    this.z,
    this.angle,
    this.halfLength,
    this.halfWidth,
    this.base,
    this.top, {
    this.vault = 0,
  });

  final double x, z, angle, halfLength, halfWidth, base, top, vault;
}

const vaultSegments = 6;

(double, double) vaultPoint(int k) => (0, 0);

final class AirportSlab {
  const AirportSlab(this.ring, this.base, this.top, {this.hall});

  final List<double> ring;
  final double base, top;
  final AirportBlock? hall;
}

class TaxiSegment {
  const TaxiSegment(this.x0, this.z0, this.x1, this.z1, {this.width = 10});

  final double x0, z0, x1, z1, width;
}

final class AirportGround {
  const AirportGround({
    required this.runways,
    required this.taxiways,
    required this.hangarLink,
    required this.apron,
    required this.pads,
    required this.stands,
    required this.fence,
    required this.cars,
    this.runwayLines = const [],
    this.runwayMarks = const [],
    this.cabs = const [],
    this.carPaints = const [],
    this.carGlass = const [],
  });

  final List<Runway> runways;
  final List<TaxiSegment> taxiways, stands, runwayLines, runwayMarks;
  final List<(double, double)> hangarLink;
  final List<double> apron, fence, carGlass;
  final List<List<double>> pads, carPaints;
  final List<AirportBlock> cars, cabs;
}

AirportGround? airportGround(World world) => null;

final class AirportPlan {
  const AirportPlan({required this.tower, required this.terminal, required this.hangars});

  final List<AirportBlock> tower, hangars;
  final AirportSlab? terminal;
}

AirportPlan? airportPlan(World world) => null;

({List<List<(double, double)>> inbound, List<List<(double, double)>> outbound}) terminalTaxiRoutes(World world) =>
    (inbound: const [], outbound: const []);

bool isAirportBuilding(World world, WorldBuilding b) => false;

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

MapOverlay roofTint(World world, FactionView view) => throw UnsupportedError('No flight game in this build');
