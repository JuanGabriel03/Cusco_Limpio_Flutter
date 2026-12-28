import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'collection_schedule.dart';
import 'district_routes.dart';
import 'road_routing.dart';

class PickupHours extends StatelessWidget {
  final DistrictRoute route;
  final DateTime? now;
  const PickupHours(this.route, {super.key, this.now});
  @override
  Widget build(BuildContext context) {
    if (!route.weekly)
      return Text('${route.displayDays} · ${route.displayHours}');
    final local = CollectionSchedule.localTime(now ?? DateTime.now());
    final am = CollectionSchedule.isMorning(local.weekday);
    Widget shift(bool morning, String days, String time) {
      final active = morning == am;
      final color = active ? const Color(0xff12664f) : const Color(0xff52615d);
      return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Icon(morning ? Icons.wb_twilight : Icons.nightlight_round,
                size: 19, color: color),
            const SizedBox(width: 8),
            Expanded(
                child:
                    Text(days, style: TextStyle(color: color, fontSize: 13))),
            const SizedBox(width: 6),
            Text(time,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: color)),
          ]));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      shift(true, CollectionSchedule.morningDays, CollectionSchedule.morning),
      shift(false, CollectionSchedule.eveningDays, CollectionSchedule.evening),
    ]);
  }
}

/// Solo consulta el motor cuando las coordenadas no coinciden con el paquete.
/// Cambio de selección: no conservar ni un fotograma de la ruta anterior.
class StreetBuilder extends StatefulWidget {
  final List<LatLng> input;
  final Widget Function(RoadPath? road, Widget status) builder;
  const StreetBuilder({super.key, required this.input, required this.builder});
  @override
  State<StreetBuilder> createState() => _StreetBuilderState();
}

class _StreetBuilderState extends State<StreetBuilder> {
  int serial = 0;
  late String signature;
  RoadPath? road;
  bool waiting = false;
  @override
  void initState() {
    super.initState();
    update();
  }

  @override
  void didUpdateWidget(StreetBuilder old) {
    super.didUpdateWidget(old);
    if (signature != RoadRouting.key(widget.input)) update();
  }

  void update() {
    final ticket = ++serial;
    signature = RoadRouting.key(widget.input);
    road = RoadRouting.lookup(widget.input);
    waiting = road == null && widget.input.length > 1;
    if (!waiting) return;
    RoadRouting.resolve(widget.input).then((value) {
      if (!mounted || ticket != serial) return;
      setState(() {
        road = value;
        waiting = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = road;
    Widget info = const SizedBox.shrink();
    if (current != null) {
      info = Text('${current.distance} por calles · OSRM / © OpenStreetMap',
          style: const TextStyle(fontSize: 12, color: Colors.black54));
    } else if (waiting) {
      info = const LinearProgressIndicator();
    } else if (widget.input.length > 1) {
      info = Row(children: [
        const Expanded(
            child: Text('No se pudo calcular el recorrido por calles.')),
        TextButton.icon(
            onPressed: () => setState(update),
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'))
      ]);
    } else if (widget.input.length == 1) {
      info = const Text('Se necesitan dos paradas para dibujar un recorrido.');
    }
    return widget.builder(current, info);
  }
}

class StreetLine extends StatelessWidget {
  final RoadPath road;
  final Color color;
  const StreetLine(this.road, this.color, {super.key});
  @override
  Widget build(BuildContext context) =>
      PolylineLayer(simplificationTolerance: 0, polylines: [
        Polyline(
            points: road.line,
            strokeWidth: 5,
            color: color,
            borderStrokeWidth: 1.5,
            borderColor: Colors.white)
      ]);
}
