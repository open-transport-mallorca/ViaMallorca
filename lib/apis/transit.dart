import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/local_storage.dart';

final tib = Tib();

final emt = Emt(
    client: EmtClient(
        token: LocalStorageApi.getEmtToken(),
        onToken: LocalStorageApi.setEmtToken));
