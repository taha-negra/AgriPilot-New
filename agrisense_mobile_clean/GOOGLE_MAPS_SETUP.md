# Integration Google Maps officielle

L'application utilise actuellement `flutter_map` avec une couche satellite ArcGIS. Pour passer a Google Maps, il faut utiliser le plugin officiel `google_maps_flutter` et une cle API Google Maps.

## Pourquoi une cle est obligatoire

Google Maps ne peut pas etre integre proprement avec une simple URL de tuiles. Pour une application Flutter Web ou mobile, il faut :

- une cle API Google Maps Platform ;
- la facturation activee sur Google Cloud ;
- l'API Maps JavaScript activee pour le Web ;
- Maps SDK for Android et Maps SDK for iOS si l'application mobile native est generee.

## Etapes a faire dans Google Cloud

1. Ouvrir Google Cloud Console.
2. Creer ou choisir un projet.
3. Activer la facturation.
4. Activer ces APIs :
   - Maps JavaScript API pour Flutter Web ;
   - Maps SDK for Android pour Android ;
   - Maps SDK for iOS pour iOS.
5. Creer une cle API.
6. Restreindre la cle :
   - Web : `http://localhost:5556/*` pendant le test, puis le domaine final ;
   - Android : package name de l'application ;
   - iOS : bundle identifier de l'application.

## Activation cote code

Quand la cle API est disponible, remplacer progressivement les widgets `FlutterMap` par le widget officiel `GoogleMap` avec :

```dart
GoogleMap(
  mapType: MapType.hybrid,
  initialCameraPosition: CameraPosition(
    target: LatLng(latitude, longitude),
    zoom: 18,
  ),
)
```

Les parcelles existantes peuvent etre conservees : leurs points GPS seront convertis en `google_maps_flutter.LatLng`, puis affiches avec `Polygon`.

## Note importante

Ne pas utiliser des URLs non officielles de tuiles Google dans `flutter_map`. Cette methode peut etre bloquee et n'est pas une integration fiable pour un PFE fonctionnel.
