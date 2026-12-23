import 'package:eclesify/ui/net_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const img = 'https://api.eclesify.com/api/v1/img/abc/cover.jpg?e=1&s=x';

  test('demande au cache de l’API la plus petite largeur qui couvre l’affichage', () {
    expect(NetImage.sizedUrl(img, 300), '$img&w=320');
    expect(NetImage.sizedUrl(img, 320), '$img&w=320');
    expect(NetImage.sizedUrl(img, 147), '$img&w=160');
    expect(NetImage.sizedUrl(img, 1000), '$img&w=1080');
  });

  test('image d’origine au-delà de la plus grande largeur, taille inconnue ou autre serveur', () {
    expect(NetImage.sizedUrl(img, 1200), img);
    expect(NetImage.sizedUrl(img, null), img);
    const wasabi = 'https://s3.us-central-1.wasabisys.com/b/cover.jpg?X-Amz-Signature=1';
    expect(NetImage.sizedUrl(wasabi, 300), wasabi);
  });
}
