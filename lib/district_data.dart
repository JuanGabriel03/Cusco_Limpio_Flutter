// Distritos de la provincia del Cusco (UBIGEO 0801).
// Centros cartográficos aproximados; no son recorridos oficiales.
class DistrictInfo {
  final String name, ubigeo, key;
  final double lat, lng;
  const DistrictInfo(this.name, this.ubigeo, this.key, this.lat, this.lng);
}

const cuscoDistricts = <DistrictInfo>[
  DistrictInfo('Cusco', '080101', 'cusco', -13.5163, -71.9781),
  DistrictInfo('Ccorca', '080102', 'ccorca', -13.5847, -72.0592),
  DistrictInfo('Poroy', '080103', 'poroy', -13.4944, -72.0447),
  DistrictInfo('San Jerónimo', '080104', 'sanjeronimo', -13.5473, -71.8861),
  DistrictInfo('San Sebastián', '080105', 'sansebastian', -13.5305, -71.9362),
  DistrictInfo('Santiago', '080106', 'santiago', -13.5340, -71.9874),
  DistrictInfo('Saylla', '080107', 'saylla', -13.5700, -71.8278),
  DistrictInfo('Wanchaq', '080108', 'wanchaq', -13.5214, -71.9667),
];

DistrictInfo? districtByName(String value) {
  for (final district in cuscoDistricts) {
    if (district.name == value) return district;
  }
  return null;
}
