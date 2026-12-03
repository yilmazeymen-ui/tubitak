import 'package:latlong2/latlong.dart' show LatLng;

import '../models/historical_place.dart';

class _PlaceSupplement {
  const _PlaceSupplement({
    this.photos = const [],
    this.sources = const [],
    this.categoryOverride,
  });

  final List<PlacePhoto> photos;
  final List<String> sources;

  /// Sunucuda henüz genel `monument` kategorisinde kayıtlı durakları yeni
  /// kategori yapısına eşler. Sunucudan farklı bir kategori atanırsa sunucu
  /// değeri korunur.
  final PlaceCategory? categoryOverride;
}

/// Sunucu veritabanında henüz eklenmemiş olan doğrulanmış yerel Eski/Yeni
/// görselleri, kaynak bağlantılarını, kategori eşlemelerini ve konumu kesin
/// tarihî durakları uygular.
///
/// Aynı durak ID'si, görsel yolu veya kaynak sunucudan zaten geliyorsa
/// tekrar eklenmez.
class CuratedPlaceSupplements {
  const CuratedPlaceSupplements._();

  static const List<String> _bookSources = [
    'Erkan Övüç, Çanakkale Kitabı (2026)',
    'Çanakkale Tarihî Görsel Arşivi',
  ];

  static const Map<String, _PlaceSupplement> _byPlaceId = {
    'saat_kulesi': _PlaceSupplement(
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/saat_kulesi/yeni_1.jpg',
          caption: '[Yeni] Çanakkale Saat Kulesi günümüz görünümü',
        ),
      ],
      sources: [
        'Görsel Kaynağı: https://selgideranilarkalir.com/tag/canakkale-fatih-camii/',
      ],
    ),
    'fatih_camii': _PlaceSupplement(
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/fatih_camii/yeni_1.jpg',
          caption: '[Yeni] Çanakkale Fatih Camii ve Haziresi günümüz görünümü',
        ),
        PlacePhoto(
          assetPath: 'assets/images/fatih_camii/eski_1.jpg',
          caption:
              '[Eski] Savaş yıllarında Büyük Cami Sokak ve Fatih Camii Haziresi',
        ),
        PlacePhoto(
          assetPath: 'assets/images/fatih_camii/eski_2.jpg',
          caption: '[Eski] 1930-40\'larda Fatih Camii minaresinden görünüm',
        ),
      ],
      sources: [
        'Görsel Kaynağı: https://www.canakkaleharbi.com/2020/04/30/canakkale-fatih-cami-ve-haziresi/',
      ],
    ),
    'ermeni_kilisesi': _PlaceSupplement(
      categoryOverride: PlaceCategory.churchSynagogue,
    ),
    'mekor_hayim_sinagogu': _PlaceSupplement(
      categoryOverride: PlaceCategory.churchSynagogue,
    ),
    'madam_hettie_konagi': _PlaceSupplement(
      categoryOverride: PlaceCategory.civilStructure,
    ),
    'yesilbas_dede_turbesi': _PlaceSupplement(
      categoryOverride: PlaceCategory.cemetery,
    ),
  };

  /// Erkan Övüç'ün Çanakkale Kitabı'ndan konumu kesin ve arşiv görselli
  /// 14 ek tarihî durak (sunucuda aynı ID ile kayıtlı değilse haritaya eklenir).
  static const List<HistoricalPlace> additionalPlaces = [
    HistoricalPlace(
      id: 'vitalis_konagi',
      stopNumber: 23,
      name: 'İtalyan Konsolosluğu (Emile Vitalis Konağı)',
      subtitle: 'İskele Meydanı • Fahri İtalyan Konsolosluğu ve Eski Rektörlük',
      category: PlaceCategory.civilStructure,
      era: HistoricalEra.ottoman,
      yearLabel: '19. yy sonu',
      coordinates: LatLng(40.149920, 26.402120),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/vitalis_konagi/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/vitalis_konagi/eski_1.jpg',
          caption:
              '[Eski] 1907 yılında İtalyan Konsolosluğu ve Emile Vitalis Konağı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/vitalis_konagi/eski_2.jpg',
          caption:
              '[Eski] 1960\'larda denizden Emile Vitalis Konağı ve Saat Kulesi',
        ),
      ],
      summary:
          'İtalya\'nın Çanakkale fahri konsolosu ve kentin su altyapısı ile Saat Kulesi\'ne bağışlarıyla tanınan Emile Vitalis\'in Saat Kulesi kuzeyindeki tarihî üç katlı konağı.',
      history:
          '19. yüzyıl sonlarında İtalyan konsolosu ve tüccar Emile Vitalis Gaptirole\'ye ait olan bu üç katlı sahil konağı, Çanakkale\'nin konsolosluklar bölgesinin en belirgin sivil yapılarındandır. Vitalis vefatında şehre su getirilmesi ve hayır işleri için 20 bin Fransız altını bağışlamıştır.',
      culturalNote:
          'Cumhuriyet döneminde uzun yıllar Çanakkale Onsekiz Mart Üniversitesi (ÇOMÜ) Rektörlük Binası olarak kullanılan yapı, günümüzde ÇOMÜ\'ye bağlı sosyal ve kültürel tesis olarak yaşatılmaktadır.',
      address: 'Kemalpaşa Mah., Saat Kulesi Kuzeyi (İskele), Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'hamidiye_tabyalari',
      stopNumber: 24,
      name: 'Anadolu Hamidiye Tabyaları',
      subtitle: 'Barbaros • Sultan II. Abdülhamid Dönemi Kıyı Savunma Tabyası',
      category: PlaceCategory.castle,
      era: HistoricalEra.ottoman,
      yearLabel: '1892',
      coordinates: LatLng(40.137498, 26.402781),
      symbolType: PlaceSymbolType.castle,
      imageFolder: 'assets/images/hamidiye_tabyalari/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/hamidiye_tabyalari/eski_1.jpg',
          caption: '[Eski] Çanakkale Savaşları döneminde Anadolu Hamidiye Tabyası',
        ),
        PlacePhoto(
          assetPath: 'assets/images/hamidiye_tabyalari/eski_2.jpg',
          caption:
              '[Eski] 1917\'de Alman İmparatoru II. Wilhelm\'in Hamidiye Tabyası ziyareti',
        ),
        PlacePhoto(
          assetPath: 'assets/images/hamidiye_tabyalari/eski_3.jpg',
          caption:
              '[Eski] 1924\'te Kazım Karabekir Paşa\'nın Hamidiye Tabyası incelemesi',
        ),
      ],
      summary:
          'Çanakkale Boğazı savunmasının güney aksındaki en önemli kıyı tahkimatı olan ve 18 Mart 1915 Deniz Zaferi\'nde kritik rol üstlenen tarihî tabya kompleksi.',
      history:
          'Sultan II. Abdülhamid döneminde Boğaz savunmasını güçlendirmek amacıyla inşa edilen Anadolu Hamidiye Tabyası, 18 Mart 1915 deniz muharebesinde Müttefik donanmasına karşı en yoğun ateşi açan merkezlerden biri olmuştur. Savaş sonrasında Alman İmparatoru II. Wilhelm (1917) ve Kazım Karabekir Paşa (1924) tarafından ziyaret edilmiştir.',
      culturalNote:
          'Restorasyon çalışmalarının ardından Çanakkale Savaşları Tarih Müzesi ve kültür parkı olarak düzenlenen tabya, kent merkezinin güney ucundaki en geniş açık hava tarih alanıdır.',
      address: 'Barbaros Mah., Aziziye Cad., Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'saricay_cinarlik',
      stopNumber: 25,
      name: 'Sarıçay, Cuma Pazarı Köprüsü ve Çınarlık Mesiresi',
      subtitle: 'Sarıçay Aksı • Tarihî Köprüler ve Eski Çınarlık Mesire Alanı',
      category: PlaceCategory.monument,
      era: HistoricalEra.ottoman,
      yearLabel: '19. yy – 20. yy',
      coordinates: LatLng(40.143600, 26.405800),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/saricay_cinarlik/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/saricay_cinarlik/eski_1.jpg',
          caption: '[Eski] 1903 yılında Sarıçay ve Cuma Pazarı Köprüsü',
        ),
        PlacePhoto(
          assetPath: 'assets/images/saricay_cinarlik/eski_2.jpg',
          caption: '[Eski] Sarıçay üzerindeki tarihî Tahta Köprü',
        ),
        PlacePhoto(
          assetPath: 'assets/images/saricay_cinarlik/eski_3.jpg',
          caption: '[Eski] Çınarlık Mesiresi\'nde geleneksel deve güreşleri',
        ),
      ],
      summary:
          'Çanakkale\'yi iki yakaya ayıran Sarıçay üzerindeki tarihî Tahta Köprü, Cuma Pazarı Köprüsü (Atatürk Köprüsü) ve eski Çınarlık Mesiresi aksı.',
      history:
          'Sarıçay kenarındaki Çınarlık Mesiresi ve Cuma Pazarı Köprüsü, 19. yüzyıl sonu ile 20. yüzyıl boyunca kentin ticaret, ulaşım ve toplumsal buluşma merkezi olmuştur. Tarihî ahşap köprüler ve dere boyundaki setboyu hattı, şehrin güney mahallelerini çarşıya bağlamıştır.',
      culturalNote:
          'Geçmişte bayram şenlikleri ve geleneksel deve güreşlerine ev sahipliği yapan Çınarlık Mesiresi\'nin bulunduğu alan, günümüzde kapalı Cuma Pazarı ve Sarıçay geçişiyle kentin canlı günlük yaşamını sürdürür.',
      address: 'Sarıçay Cad. & Atatürk Köprüsü Çevresi, Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'buyuk_hamam',
      stopNumber: 26,
      name: 'Tarihî Büyük Hamam',
      subtitle: 'Büyük Hamam Sokak • Klasik Osmanlı Kent Hamamı',
      category: PlaceCategory.civilStructure,
      era: HistoricalEra.ottoman,
      yearLabel: 'Osmanlı Dönemi',
      coordinates: LatLng(40.145515, 26.404937),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/buyuk_hamam/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/buyuk_hamam/eski_1.jpg',
          caption: '[Eski] 1940\'larda Büyük Hamam Sokak ve tarihî Büyük Hamam',
        ),
        PlacePhoto(
          assetPath: 'assets/images/buyuk_hamam/yeni_1.jpg',
          caption:
              '[Yeni] Büyük Hamam\'ın 1940\'lar ve 2020\'ler karşılaştırmalı görünümü',
        ),
      ],
      summary:
          'Bulunduğu sokağa adını veren, Kurşunlu Camii ile Mekor Hayim Sinagogu arasındaki çok kültürlü mahalle dokusunun merkezinde yer alan tarihî Osmanlı hamamı.',
      history:
          'Osmanlı dönemi Çanakkale kent merkezinde günlük yaşam ve temizlik kültürünün odak noktalarından biri olan Büyük Hamam, adını verdiği Büyük Hamam Sokağı üzerinde günümüze kadar ulaşan nadir sivil yapılardandır.',
      culturalNote:
          'Tarihî Çınarlık ve eski Yahudi Mahallesi aksı üzerinde, Kurşunlu Camii, eski fırınlar ve Mekor Hayim Sinagogu ile aynı yürüyüş güzergâhında yer alır.',
      address: 'Namık Kemal Mah., Büyük Hamam Sk. No:30, Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'cumhuriyet_meydani',
      stopNumber: 27,
      name: 'Cumhuriyet Meydanı ve Eski Müslüman Mezarlığı',
      subtitle: 'Kemalpaşa • Tarihî Mezarlık Alanı ve Kentin Ana Meydanı',
      category: PlaceCategory.monument,
      era: HistoricalEra.republic,
      yearLabel: '19. yy – 20. yy',
      coordinates: LatLng(40.148920, 26.404604),
      symbolType: PlaceSymbolType.clockTower,
      imageFolder: 'assets/images/cumhuriyet_meydani/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/cumhuriyet_meydani/eski_1.jpg',
          caption:
              '[Eski] Cumhuriyet Meydanı yerinde bulunan eski Müslüman Mezarlığı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/cumhuriyet_meydani/eski_2.jpg',
          caption: '[Eski] 18 Mart 1950\'de Cumhuriyet Meydanı törenleri',
        ),
        PlacePhoto(
          assetPath: 'assets/images/cumhuriyet_meydani/yeni_1.jpg',
          caption: '[Yeni] 2020\'lerde Cumhuriyet Meydanı görünümü',
        ),
      ],
      summary:
          'Osmanlı döneminde Çanakkale\'nin en büyük Müslüman Mezarlığı olarak kullanılan, Cumhuriyet döneminde ise 18 Mart törenlerinin merkezi haline gelen kent meydanı.',
      history:
          '1920\'li yıllara kadar geniş bir Müslüman mezarlığı olan alan, Cumhuriyet dönemi imar düzenlemeleriyle meydan, garaj ve pazar alanı olarak şekillenmiştir. 1950\'lerden itibaren Atatürk Anıtı çevresinde 18 Mart Çanakkale Zaferi anma törenlerinin simge mekânı olmuştur.',
      culturalNote:
          'Eski arşiv fotoğraflarında mezarlık duvarları, eski belediye garajı ve Taş Mektep (Öğretmenevi) silüetiyle kentin yüz yıllık kentsel dönüşümünü tek noktada izleme imkânı sunar.',
      address: 'Kemalpaşa Mah., Cumhuriyet Meydanı, Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'rum_kiz_lisesi',
      stopNumber: 28,
      name: 'Rum Kız Lisesi (İstiklal İlkokulu)',
      subtitle: 'Asaf Paşa Caddesi • Tarihî Rum Kız Mektebi ve İlkokul Binası',
      category: PlaceCategory.stateBuilding,
      era: HistoricalEra.ottoman,
      yearLabel: '1900\'ler başı',
      coordinates: LatLng(40.147616, 26.407400),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/rum_kiz_lisesi/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/rum_kiz_lisesi/eski_1.jpg',
          caption:
              '[Eski] 1900\'lerin başında Rum Kız Lisesi (İstiklal İlkokulu)',
        ),
        PlacePhoto(
          assetPath: 'assets/images/rum_kiz_lisesi/eski_2.jpg',
          caption: '[Eski] 1930\'larda İstiklal İlkokulu binası',
        ),
      ],
      summary:
          'Osmanlı döneminde Çanakkale Rum cemaati tarafından Kız Mektebi olarak inşa edilen, Cumhuriyet döneminde İstiklal İlkokulu adıyla eğitime devam eden tarihî okul.',
      history:
          'Asaf Paşa Caddesi üzerinde 1900\'lerin başında inşa edilen okul binası, 1912 Mürefte Depremi\'ne ve kentin geçirdiği büyük dönüşümlere tanıklık etmiştir. Cumhuriyetin ilanıyla birlikte İstiklal İlkokulu olarak hizmet vermeyi sürdürmüştür.',
      culturalNote:
          'Hemen yan sokağındaki Rum Erkek Lisesi (Cumhuriyet Ortaokulu) ile birlikte Çanakkale\'nin 20. yüzyıl başındaki çok kültürlü eğitim mirasının en somut örneklerinden biridir.',
      address: 'İsmetpaşa Mah., Asaf Paşa Cad. No:81, Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'rum_erkek_lisesi',
      stopNumber: 29,
      name: 'Rum Erkek Lisesi (Cumhuriyet Ortaokulu)',
      subtitle: 'Hasan Mevsuf Sokak • Tarihî Rum Erkek Mektebi ve Cumhuriyet Okulu',
      category: PlaceCategory.stateBuilding,
      era: HistoricalEra.ottoman,
      yearLabel: '1900\'ler başı',
      coordinates: LatLng(40.148500, 26.407758),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/rum_erkek_lisesi/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/rum_erkek_lisesi/eski_1.jpg',
          caption: '[Eski] 1922 yılında Rum Erkek Lisesi / Cumhuriyet Okulu',
        ),
        PlacePhoto(
          assetPath: 'assets/images/rum_erkek_lisesi/eski_2.jpg',
          caption:
              '[Eski] 1930\'larda Cumhuriyet Okulu önünde 23 Nisan kutlamaları',
        ),
        PlacePhoto(
          assetPath: 'assets/images/rum_erkek_lisesi/yeni_1.jpg',
          caption: '[Yeni] 2022 yılında Cumhuriyet Ortaokulu günümüz görünümü',
        ),
      ],
      summary:
          'Hasan Mevsuf Sokağı\'nda yer alan, geçmişte Rum Erkek Mektebi olarak inşa edilip Cumhuriyet döneminde Cumhuriyet İlköğretim/Ortaokulu adıyla hizmet veren tarihî eğitim yapısı.',
      history:
          'Eski Rum Kız Mektebi\'nin hemen solundaki Hasan Mevsuf Sokağı\'nda yükselen taş okul binası, 1920\'lerden itibaren Cumhuriyet Okulu olarak kullanılmış ve 1930\'larda sokakta düzenlenen 23 Nisan bayram kutlamalarına sahne olmuştur.',
      culturalNote:
          'Yüzyılı aşkın süredir kesintisiz biçimde eğitim kurumu olarak kullanılmasıyla Çanakkale\'nin yaşayan tarihî kamu yapıları arasında özel bir yere sahiptir.',
      address: 'İsmetpaşa Mah., Hasan Mevsuf Sk., Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'memleket_hastanesi',
      stopNumber: 30,
      name: 'Atıf Bey Mektebi ve Memleket (Devlet) Hastanesi',
      subtitle: 'Hasan Mevsuf Sokak • 1918 Mektebi ve 1938 Memleket Hastanesi',
      category: PlaceCategory.stateBuilding,
      era: HistoricalEra.republic,
      yearLabel: '1918 – 1938',
      coordinates: LatLng(40.149194, 26.407989),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/memleket_hastanesi/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/memleket_hastanesi/eski_1.jpg',
          caption: '[Eski] 1918 yılında Atıf Bey Mektebi binası',
        ),
        PlacePhoto(
          assetPath: 'assets/images/memleket_hastanesi/eski_2.jpg',
          caption:
              '[Eski] 1938 yılında Çanakkale Memleket (Devlet) Hastanesi görünümü',
        ),
      ],
      summary:
          '1918\'de Atıf Bey Mektebi, 1938\'den itibaren ise Çanakkale Memleket ve Eski Devlet Hastanesi olarak kente hizmet veren tarihî kamu yerleşkesi.',
      history:
          'Cumhuriyet Ortaokulu\'nun hemen devamında yer alan bu kamu alanı, geç Osmanlı ve erken Cumhuriyet döneminde Atıf Bey Mektebi olarak anılmış; 1938 yılında Memleket Hastanesi binasıyla Çanakkale\'nin modern sivil sağlık hizmetlerinin merkezi haline gelmiştir.',
      culturalNote:
          'Çanakkale kent hafızasında nesiller boyunca Eski Devlet Hastanesi olarak yer eden alan, şehrin sağlık ve eğitim tarihini aynı parselde birleştirir.',
      address: 'İsmetpaşa Mah., Hasan Mevsuf Sk., Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'calvert_yalisi',
      stopNumber: 31,
      name: 'Calvert Yalısı (Şatosu) ve Halk Bahçesi',
      subtitle: 'Kayserili Ahmet Paşa Cad. • Frank Calvert Konağı ve Kent Parkı',
      category: PlaceCategory.civilStructure,
      era: HistoricalEra.ottoman,
      yearLabel: '19. yy',
      coordinates: LatLng(40.150708, 26.406398),
      symbolType: PlaceSymbolType.castle,
      imageFolder: 'assets/images/calvert_yalisi/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/calvert_yalisi/eski_1.jpg',
          caption:
              '[Eski] 1918 yılında Fahri İngiliz Konsolosu Frank Calvert\'in Yalısı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/calvert_yalisi/eski_2.jpg',
          caption: '[Eski] 1974 yılında Halk Bahçesi Kordon kapısı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/calvert_yalisi/yeni_1.jpg',
          caption:
              '[Yeni] Calvert Yalısı ve Halk Bahçesi alanının günümüz görünümü',
        ),
      ],
      summary:
          'Troya\'nın keşfinde öncü rol oynayan Fahri İngiliz Konsolosu Frank Calvert\'in günümüze ulaşmayan şato görünümlü yalısı ve bugün Halk Bahçesi olarak kullanılan bahçesi.',
      history:
          '19. yüzyılda Kayserili Ahmet Paşa Caddesi üzerinde yer alan Calvert Yalısı, 1912 Depremi\'nde hasar görmüş ve 20. yüzyılın ortalarında yıkılmıştır. Yalının İngiliz Mezarlığı\'na kadar uzanan geniş bahçesi ise Çanakkale\'nin en sevilen kent parkı Halk Bahçesi\'ne dönüşmüştür.',
      culturalNote:
          'Troya arkeolojisi tarihinde Heinrich Schliemann\'dan önce Hisarlık Tepesi\'ni tespit eden Frank Calvert\'in yaşadığı bu alan, Çanakkale\'nin uluslararası kültürel mirasında müstesna bir yere sahiptir.',
      address: 'Cevat Paşa Mah., Kayserili Ahmet Paşa Cad. (Halk Bahçesi), Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'ingiliz_mezarligi',
      stopNumber: 32,
      name: 'Çanakkale İngiliz Mezarlığı',
      subtitle: 'İsmetpaşa • Tarihî İngiliz ve Yabancı Sakinler Mezarlığı',
      category: PlaceCategory.cemetery,
      era: HistoricalEra.ottoman,
      yearLabel: '19. yy – 1915',
      coordinates: LatLng(40.145755, 26.415211),
      symbolType: PlaceSymbolType.clockTower,
      imageFolder: 'assets/images/ingiliz_mezarligi/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/ingiliz_mezarligi/eski_1.jpg',
          caption: '[Eski] 1915 yılında Çanakkale İngiliz Mezarlığı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/ingiliz_mezarligi/eski_2.jpg',
          caption: '[Eski] 1915 arşivinden İngiliz Mezarlığı genel görünümü',
        ),
      ],
      summary:
          '19. yüzyıldan itibaren Çanakkale\'de görev yapan İngiliz konsolosluk mensupları, Levanten aileler ve 1915 dönemine ait definlerin yer aldığı tarihî mezarlık.',
      history:
          'Calvert Yalısı\'nın bahçe sınırının uzandığı doğu kesimde tesis edilen İngiliz Mezarlığı, 19. yüzyıl ve 20. yüzyıl başlarında Çanakkale\'de yaşayan konsolosluk görevlileri ve yabancı uyruklu sakinlerin defnedildiği tarihî anıt mezarlıktır.',
      culturalNote:
          'Eski Çınarlık fotoğraflarında yüksek servi ve çam ağaçlarıyla ufukta seçilen mezarlık, Çanakkale\'nin liman ve konsolosluklar kenti kimliğinin önemli tanıklarından biridir.',
      address: 'İsmetpaşa Mah., İngiliz Mezarlığı, Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'whittall_sahil_sihhiye',
      stopNumber: 33,
      name: 'Whittall Konağı / Sahil Sıhhiye (ÇASAMER)',
      subtitle: 'Kordon Boyu • Tarihî Sahil Sıhhiye ve Çanakkale Savaşları Araştırma Merkezi',
      category: PlaceCategory.stateBuilding,
      era: HistoricalEra.ottoman,
      yearLabel: '1900\'ler',
      coordinates: LatLng(40.152328, 26.406763),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/whittall_sahil_sihhiye/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/whittall_sahil_sihhiye/eski_1.jpg',
          caption:
              '[Eski] 1918 yılında Kordon\'da Sahil Sıhhiye / Whittall Konağı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/whittall_sahil_sihhiye/eski_2.jpg',
          caption:
              '[Eski] Tarihî Sahil Sıhhiye (ÇASAMER) ve Madam Hettie Konağı hattı',
        ),
        PlacePhoto(
          assetPath: 'assets/images/whittall_sahil_sihhiye/yeni_1.jpg',
          caption: '[Yeni] Sahil Sıhhiye / ÇASAMER binasının dünü ve bugünü',
        ),
      ],
      summary:
          'Kordon Boyu\'nda Madam Hettie Konağı\'nın hemen yanında yer alan, geçmişte Whittall Konağı ve Sahil Sıhhiye binası olarak kullanılan tescilli tarihî yapı.',
      history:
          '20. yüzyıl başında Kordon Boyu\'nun seçkin Levanten konaklarından biri olarak inşa edilen Whittall Konağı, uzun yıllar Sahil Sıhhiye (Sağlık Denetleme) binası, Piri Reis Müzesi ve ardından restore edilerek Çanakkale Savaşları Araştırma Merkezi (ÇASAMER) olarak hizmet vermiştir.',
      culturalNote:
          'Kordon yürüyüş hattında Boğaz\'a nazır özgün mimarisiyle ayakta kalan nadir yapılardan biri olan bina, Çanakkale Savaşları arşiv ve araştırma çalışmalarına ev sahipliği yapar.',
      address: 'Cevat Paşa Mah., Kayserili Ahmet Paşa Cad. No:32 (Kordon), Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'kirmizi_magaza_buzhane',
      stopNumber: 34,
      name: 'Kırmızı Mağaza ve Buzhane (Morabbin Parkı)',
      subtitle: 'Kordon Boyu • Tarihî Kıyı Ticaret ve Soğuk Hava Deposu',
      category: PlaceCategory.bazaar,
      era: HistoricalEra.ottoman,
      yearLabel: '1920\'ler – 1960\'lar',
      coordinates: LatLng(40.151704, 26.404809),
      symbolType: PlaceSymbolType.bazaar,
      imageFolder: 'assets/images/kirmizi_magaza_buzhane/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/kirmizi_magaza_buzhane/eski_1.jpg',
          caption: '[Eski] Kordon Boyu\'nda tarihî Kırmızı Mağaza',
        ),
        PlacePhoto(
          assetPath: 'assets/images/kirmizi_magaza_buzhane/eski_2.jpg',
          caption:
              '[Eski] 1960\'larda bugünkü Morabbin Parkı yerindeki Buzhane ve Soğuk Hava Deposu',
        ),
      ],
      summary:
          'Bugün Truva Atı ve Morabbin Parkı çevresinde yer alan, 1920\'lerden 1960\'lara kadar Kordon ticaret hayatının simgesi olmuş ancak günümüze ulaşmayan tarihî yapılar.',
      history:
          'Kordon Boyu\'nun sahil şeridinde yer alan Kırmızı Mağaza ve hemen devamındaki Buzhane (Soğuk Hava Deposu), 20. yüzyılın ilk yarısında Çanakkale\'nin liman ticareti ve balıkçılık ekonomisinde önemli işlev üstlenmiştir.',
      culturalNote:
          'Günümüzde yerinde Morabbin Parkı ve Truva Otel aksı bulunan bu nokta, 1920\'ler ve 1960\'lar fotoğraflarıyla Kordon\'un kıyı değişimini gözler önüne serer.',
      address: 'Cevat Paşa Mah., Kordon Boyu (Morabbin Parkı), Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'hasan_rami_pasa_kislalari',
      stopNumber: 35,
      name: 'Hasan Rami Paşa Kışlaları (18 Mart İlkokulu)',
      subtitle: 'İnönü Caddesi • Tarihî Kışla, Konak ve 18 Mart İlkokulu',
      category: PlaceCategory.stateBuilding,
      era: HistoricalEra.ottoman,
      yearLabel: '1900\'ler başı',
      coordinates: LatLng(40.156470, 26.412266),
      symbolType: PlaceSymbolType.castle,
      imageFolder: 'assets/images/hasan_rami_pasa_kislalari/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/hasan_rami_pasa_kislalari/eski_1.jpg',
          caption:
              '[Eski] 1900\'lerin başında İnönü Caddesi\'nden Hasan Paşa Sokağı ve 18 Mart İlkokulu',
        ),
        PlacePhoto(
          assetPath: 'assets/images/hasan_rami_pasa_kislalari/eski_2.jpg',
          caption:
              '[Eski] İşgal döneminde Hasan Paşa Sokağı girişi ve kışla çevresi',
        ),
      ],
      summary:
          'Necip Paşa Camii\'nden Hasan Paşa Sokağı ve İnönü Caddesi aksına uzanan, Hasan Rami Paşa Kışlaları ve tarihî 18 Mart İlkokulu binasının bulunduğu askerî-idari bölge.',
      history:
          'Osmanlı Bahriye Nazırlarından Hasan Rami Paşa dönemine tarihlenen kışla ve konak yapıları, Çanakkale\'nin kuzey çıkışındaki askerî kuşağın çekirdeğini oluşturmuştur. Köşedeki tarihî bina 1915\'ten itibaren eğitim ve sağlık amaçlı kullanılmış, Cumhuriyet döneminde 18 Mart İlkokulu olarak hizmet vermiştir.',
      culturalNote:
          'Hemen yakınındaki Asker Hamamı (Seramik Müzesi) ve Koruma Kurulu binalarıyla birlikte geç Osmanlı askerî-kamu mimarisinin Çanakkale\'deki bütünlüklü örneklerinden biridir.',
      address: 'Cevat Paşa Mah., İnönü Cad. & Hasanpaşa Sk. Köşesi, Merkez / Çanakkale',
      sources: _bookSources,
    ),
    HistoricalPlace(
      id: 'askeri_hastane',
      stopNumber: 36,
      name: 'Çanakkale Askerî Hastanesi (Hastane Bayırı)',
      subtitle: 'Hastane Bayırı • 1870 Tarihli Kale-i Sultaniye Askerî Hastanesi',
      category: PlaceCategory.stateBuilding,
      era: HistoricalEra.ottoman,
      yearLabel: '1870',
      coordinates: LatLng(40.154829, 26.411409),
      symbolType: PlaceSymbolType.castle,
      imageFolder: 'assets/images/askeri_hastane/',
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/askeri_hastane/eski_1.jpg',
          caption:
              '[Eski] 1870 yapımı Çanakkale Askerî Hastanesi (1880\'ler)',
        ),
        PlacePhoto(
          assetPath: 'assets/images/askeri_hastane/eski_2.jpg',
          caption:
              '[Eski] 1920\'lerde denizden Çanakkale Askerî Hastanesi görünümü',
        ),
        PlacePhoto(
          assetPath: 'assets/images/askeri_hastane/yeni_1.jpg',
          caption:
              '[Yeni] Askerî Hastane alanının aynı açıdan günümüz görünümü',
        ),
      ],
      summary:
          '1870 yılında inşa edilen, Çanakkale Savaşları sırasında cepheden getirilen yaralı Mehmetçiklerin tedavi edildiği ve bölgeye adını veren tarihî Askerî Hastane.',
      history:
          'Eski adıyla Kale-i Sultaniye Hastahane-i Askeriyye, 1870 yılında Boğaz\'a hâkim tepe üzerinde (bugünkü Hastane Bayırı) inşa edilmiştir. 1915 Çanakkale Muharebeleri boyunca ağır bombardıman altında yaralı askerlerin tedavisinde hayati görev üstlenmiştir.',
      culturalNote:
          'Necip Paşa Camii\'nden ve denizden bakıldığında kentin kuzey silüetini belirleyen yapı, günümüzde Hastane Bayırı adında ve çevresindeki şehitlik hatırasında yaşamaktadır.',
      address: 'Cevat Paşa – Esenler Sınırı, Hastane Bayırı Mevkii, Merkez / Çanakkale',
      sources: _bookSources,
    ),
  ];

  static String _normalizeKey(String text) {
    return text
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ı', 'i')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
  }

  /// Sunucudan gelen duraklara yerel görsel/kategori yamalarını uygular ve
  /// sunucuda henüz bulunmayan [additionalPlaces] duraklarını tekilleştirerek ekler.
  static List<HistoricalPlace> mergeWithServerPlaces(
    List<HistoricalPlace> serverPlaces, {
    bool includeAdditionalPlaces = true,
  }) {
    final supplemented = serverPlaces.map(apply).toList();
    if (!includeAdditionalPlaces) return supplemented;

    final existingIds = supplemented.map((p) => p.id.toLowerCase()).toSet();
    final existingNames = supplemented.map((p) => _normalizeKey(p.name)).toSet();

    var nextStop = 0;
    for (final p in supplemented) {
      if (p.stopNumber > nextStop) nextStop = p.stopNumber;
    }

    for (final extra in additionalPlaces) {
      final hasId = existingIds.contains(extra.id.toLowerCase());
      final hasName = existingNames.contains(_normalizeKey(extra.name));
      if (hasId || hasName) continue;

      nextStop++;
      supplemented.add(
        HistoricalPlace(
          id: extra.id,
          stopNumber: nextStop,
          name: extra.name,
          subtitle: extra.subtitle,
          category: extra.category,
          era: extra.era,
          yearLabel: extra.yearLabel,
          coordinates: extra.coordinates,
          symbolType: extra.symbolType,
          imageFolder: extra.imageFolder,
          photos: extra.photos,
          summary: extra.summary,
          history: extra.history,
          culturalNote: extra.culturalNote,
          address: extra.address,
          sources: extra.sources,
          isLocalCustom: extra.isLocalCustom,
        ),
      );
    }

    supplemented.sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
    return supplemented;
  }

  static HistoricalPlace apply(HistoricalPlace place) {
    final supplement = _byPlaceId[place.id];
    if (supplement == null) return place;

    final effectiveCategory =
        supplement.categoryOverride != null &&
                place.category == PlaceCategory.monument
            ? supplement.categoryOverride!
            : place.category;

    final existingPaths =
        place.photos.map((p) => p.assetPath.trim().toLowerCase()).toSet();
    final mergedPhotos = List<PlacePhoto>.from(place.photos);
    for (final extra in supplement.photos) {
      if (!existingPaths.contains(extra.assetPath.trim().toLowerCase())) {
        mergedPhotos.add(extra);
      }
    }

    final existingSources =
        place.sources.map((s) => s.trim().toLowerCase()).toSet();
    final mergedSources = List<String>.from(place.sources);
    for (final source in supplement.sources) {
      if (!existingSources.contains(source.trim().toLowerCase())) {
        mergedSources.add(source);
      }
    }

    if (effectiveCategory == place.category &&
        mergedPhotos.length == place.photos.length &&
        mergedSources.length == place.sources.length) {
      return place;
    }

    return HistoricalPlace(
      id: place.id,
      stopNumber: place.stopNumber,
      name: place.name,
      subtitle: place.subtitle,
      category: effectiveCategory,
      era: place.era,
      yearLabel: place.yearLabel,
      coordinates: place.coordinates,
      symbolType: place.symbolType,
      imageFolder: place.imageFolder,
      photos: mergedPhotos,
      summary: place.summary,
      history: place.history,
      culturalNote: place.culturalNote,
      address: place.address,
      sources: mergedSources,
      isLocalCustom: place.isLocalCustom,
    );
  }
}
