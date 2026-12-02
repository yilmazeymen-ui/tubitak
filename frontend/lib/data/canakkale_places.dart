import 'package:latlong2/latlong.dart';

import '../models/historical_place.dart';

/// Çanakkale merkez harita başlangıç konumu.
const LatLng canakkaleCenter = LatLng(40.1494, 26.4036);

/// Haritanın Çanakkale ve çevresiyle sınırlanması için coğrafi sınırlar.
const LatLng canakkaleSouthWestBound = LatLng(39.70, 25.85);
const LatLng canakkaleNorthEastBound = LatLng(40.55, 27.10);

/// "Adım Adım Çanakkale" harita durakları.
///
/// Yeni bir görsel eklemek için ilgili klasöre fotoğrafı koyup (örn. `1.jpg`)
/// `photos` listesindeki `assetPath` alanını güncellemeniz yeterlidir.
const List<HistoricalPlace> canakkalePlaces = [
  HistoricalPlace(
    id: 'truva_ati',
    stopNumber: 1,
    name: 'Truva Atı',
    subtitle: 'Kordon Boyu • Antik Miras Simgesi',
    category: PlaceCategory.monument,
    era: HistoricalEra.antiquity,
    yearLabel: '2004 (Film Yapımı)',
    coordinates: LatLng(40.153400, 26.408700),
    symbolType: PlaceSymbolType.trojanHorse,
    imageFolder: 'assets/images/truva_ati/',
    photos: [
      PlacePhoto(
        assetPath: 'assets/images/truva_ati/1.jpg',
        caption: 'Çanakkale Kordon Boyu\'ndaki Truva Atı görünümü',
      ),
      PlacePhoto(
        assetPath: 'assets/images/truva_ati/2.jpg',
        caption: 'Boğaz manzarası eşliğinde Truva Atı detayı',
      ),
    ],
    summary:
        'Homeros\'un İlyada destanından ilham alan ve Çanakkale sahil şeridinin en tanınmış simgesi haline gelen dev tahta at heykeli.',
    history:
        '2004 yılında çekilen "Troy" filmi için hazırlanan bu anıtsal maket, çekimlerin ardından Çanakkale\'ye hediye edilerek Kordon Boyu\'na yerleştirildi. Troya Antik Kenti\'nin binlerce yıllık kültürel mirasını şehir merkezinde ziyaretçilerle buluşturur.',
    culturalNote:
        'Kordon yürüyüşünün buluşma noktası olan Truva Atı, hem antik dönem efsanelerini hem de modern kent kültürünü bir araya getirir. Hemen yanında Troya Ören Yeri\'nin kabartmalı bir maketi de bulunur.',
    address: 'Cevat Paşa Mah., Kayserili Ahmet Paşa Cd. (Kordon Boyu), Merkez / Çanakkale',
    sources: [
      'Çanakkale İl Kültür ve Turizm Müdürlüğü',
      'Troya Müzesi Arşiv Bilgileri',
    ],
  ),
  HistoricalPlace(
    id: 'saat_kulesi',
    stopNumber: 2,
    name: 'Çanakkale Saat Kulesi',
    subtitle: 'İskele Meydanı • Osmanlı Kent Anıtı',
    category: PlaceCategory.clockTower,
    era: HistoricalEra.ottoman,
    yearLabel: '1897',
    coordinates: LatLng(40.149612, 26.402049),
    symbolType: PlaceSymbolType.clockTower,
    imageFolder: 'assets/images/saat_kulesi/',
    photos: [
      PlacePhoto(
        assetPath: 'assets/images/saat_kulesi/1.jpg',
        caption: 'Çanakkale Saat Kulesi genel cephe görünümü',
      ),
      PlacePhoto(
        assetPath: 'assets/images/saat_kulesi/2.jpg',
        caption: 'Saat Kulesi çeşmesi ve taş işçiliği detayı',
      ),
    ],
    summary:
        'II. Abdülhamid döneminde inşa edilen, dört yöne bakan saat kadranları ve kesme Ayvalık taşı mimarisiyle Çanakkale\'nin tarihî odak noktası.',
    history:
        '1897 yılında İtalyan konsoloslarından Emili Vitalis\'in vasiyetiyle bıraktığı bağışla inşa edilmiştir. Beş katlı, kare planlı kule yukarı doğru daralan zarif bir silüete sahiptir; zemin katında dönemin kent kültürünü yansıtan bir çeşme yer alır.',
    culturalNote:
        'Feribot iskelesine yalnızca birkaç adım mesafede yer alan Saat Kulesi, yüzyılı aşkın süredir Çanakkalelilerin günlük yaşamında yön ve buluşma noktası olmayı sürdürmektedir.',
    address: 'Kemalpaşa Mah., Saat Kulesi Meydanı, Merkez / Çanakkale',
    sources: [
      'TDV İslâm Ansiklopedisi — Osmanlı Saat Kuleleri',
      'Çanakkale Belediyesi Kent Rehberi',
    ],
  ),
  HistoricalPlace(
    id: 'yali_camii',
    stopNumber: 3,
    name: 'Yalı Camii',
    subtitle: 'Tarihî Merkez • Osmanlı Camii Mimarisi',
    category: PlaceCategory.mosque,
    era: HistoricalEra.ottoman,
    yearLabel: '1854',
    coordinates: LatLng(40.148960, 26.402380),
    symbolType: PlaceSymbolType.mosque,
    imageFolder: 'assets/images/yali_camii/',
    photos: [
      PlacePhoto(
        assetPath: 'assets/images/yali_camii/1.jpg',
        caption: 'Yalı Camii dış görünümü ve minaresi',
      ),
      PlacePhoto(
        assetPath: 'assets/images/yali_camii/2.jpg',
        caption: 'Cami avlusu ve mimari detayları',
      ),
    ],
    summary:
        'Çanakkale\'nin tarihî çarşı dokusu içinde, Saat Kulesi\'ne komşu konumda yer alan 19. yüzyıl Osmanlı ibadethanesi.',
    history:
        '19. yüzyıl ortalarında inşa edilen Yalı Camii, Çanakkale merkezinin geleneksel mahalle ve ticaret hayatıyla bütünleşmiş önemli yapılarından biridir. Zaman içinde geçirdiği onarımlarla özgün dokusunu koruyarak günümüze ulaşmıştır.',
    culturalNote:
        'Saat Kulesi, eski hanlar ve Aynalı Çarşı aksının tam üzerinde konumlanması, Osmanlı şehir planlamasında cami-çarşı-meydan ilişkisinin güzel bir örneğini sunar.',
    address: 'Kemalpaşa Mah., Çarşı Caddesi çevresi, Merkez / Çanakkale',
    sources: [
      'Çanakkale Kültür Envanteri',
      'Vakıflar Genel Müdürlüğü Kayıtları',
    ],
  ),
  HistoricalPlace(
    id: 'aynali_carsi',
    stopNumber: 4,
    name: 'Aynalı Çarşı',
    subtitle: 'Tarihî Bedesten • Türkülerin Çarşısı',
    category: PlaceCategory.bazaar,
    era: HistoricalEra.ottoman,
    yearLabel: '1890',
    coordinates: LatLng(40.146503, 26.403804),
    symbolType: PlaceSymbolType.bazaar,
    imageFolder: 'assets/images/aynali_carsi/',
    photos: [
      PlacePhoto(
        assetPath: 'assets/images/aynali_carsi/1.jpg',
        caption: 'Aynalı Çarşı tarihî giriş kapısı',
      ),
      PlacePhoto(
        assetPath: 'assets/images/aynali_carsi/2.jpg',
        caption: 'Çarşı içi kemerli koridor ve dükkânlar',
      ),
    ],
    summary:
        'Çanakkale Türküsü ile hafızalara kazınan, 1890 yılında yaptırılan ve kent ticaret kültürünü yaşatan tarihî kapalı çarşı.',
    history:
        '1890 yılında II. Abdülhamid döneminde Eliyo Hallio tarafından inşa ettirilmiştir. Gelibolu ve Çanakkale Savaşları sırasında hasar gören çarşı, sonraki dönemlerde restore edilerek yeniden kentin kültürel ve ticari yaşamına kazandırılmıştır.',
    culturalNote:
        '"Çanakkale içinde aynalı çarşı" dizeleriyle tüm Türkiye\'nin bildiği yapı, günümüzde el sanatları ve yöresel ürün dükkânlarıyla canlı bir sosyal kültür mekânıdır.',
    address: 'Kemalpaşa Mah., Çarşı Cd., Merkez / Çanakkale',
    sources: [
      'Çanakkale İl Kültür ve Turizm Müdürlüğü',
      'Çanakkale Kent Müzesi ve Arşivi',
    ],
  ),
  HistoricalPlace(
    id: 'cimenlik_kalesi',
    stopNumber: 5,
    name: 'Çimenlik Kalesi',
    subtitle: 'Kale-i Sultaniye • Boğaz Savunma Kalesi',
    category: PlaceCategory.castle,
    era: HistoricalEra.ottoman,
    yearLabel: '1462',
    coordinates: LatLng(40.146390, 26.399170),
    symbolType: PlaceSymbolType.castle,
    imageFolder: 'assets/images/cimenlik_kalesi/',
    photos: [
      PlacePhoto(
        assetPath: 'assets/images/cimenlik_kalesi/1.jpg',
        caption: 'Çimenlik Kalesi surları ve iç kale görünümü',
      ),
      PlacePhoto(
        assetPath: 'assets/images/cimenlik_kalesi/2.jpg',
        caption: 'Deniz Müzesi bahçesi ve Nusret Mayın Gemisi maketi',
      ),
    ],
    summary:
        'Fatih Sultan Mehmet tarafından Çanakkale Boğazı\'nın güvenliği için 1462 yılında yaptırılan, bugün Deniz Müzesi\'ne ev sahipliği yapan görkemli kale.',
    history:
        'Boğaz\'ın en dar noktalarından birinde, karşı yakadaki Kilitbahir Kalesi ile birlikte inşa edilen Çimenlik Kalesi (Kale-i Sultaniye), hem Osmanlı döneminde hem de 1915 Çanakkale Deniz Savaşları\'nda stratejik savunma görevi üstlenmiştir.',
    culturalNote:
        'Kale bahçesinde yer alan tarihî toplar ve Nusret Mayın Gemisi\'nin birebir maketi, ziyaretçilere Çanakkale deniz tarihini yerinde deneyimleme olanağı sunar.',
    address: 'Fevzipaşa Mah., Çanakkale Deniz Müzesi Komutanlığı, Merkez / Çanakkale',
    sources: [
      'Çanakkale Deniz Müzesi Resmî Bilgileri',
      'TDV İslâm Ansiklopedisi — Çanakkale Boğazı Kaleleri',
    ],
  ),
];
