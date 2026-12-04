import '../services/zonal_service.dart';
import 'zonal_provider.dart';

/// State provider for the "My Division" module (Division sites & maintenance complaints).
class DivisionProvider extends ZonalProvider {
  DivisionProvider({ZonalService? service})
      : super(
          service: service ?? ZonalService.division(),
          initialSites: const [],
          loadCashHistory: false,
        );
}
