/// Dos grupos complementarios con hora local de Cusco.
class CollectionSchedule {
  static const morningDays = 'Lunes y miércoles';
  static const eveningDays = 'Martes, jueves, viernes, sábado y domingo';
  static const morning = '05:00–06:00';
  static const evening = '21:00';
  static const days = '$morningDays | $eveningDays';
  static const hours = '$morning | $evening';

  static bool missing(String value) {
    final v = value.trim().toLowerCase();
    return v.isEmpty ||
        v.contains('confirmar') ||
        v.contains('sin horario') ||
        v.contains('pendiente') ||
        v.contains('por definir') ||
        v == 'null';
  }

  static bool useDefault(String d, String h) =>
      missing(d) || missing(h) || (d.trim() == days && h.trim() == hours);

  static bool isMorning(int weekday) =>
      weekday == DateTime.monday || weekday == DateTime.wednesday;

  static DateTime localTime(DateTime now) =>
      now.toUtc().subtract(const Duration(hours: 5));
}
