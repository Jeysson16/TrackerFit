import 'package:flutter/material.dart';

class FoodVisualSpec {
  const FoodVisualSpec({
    required this.emoji,
    required this.background,
    required this.border,
  });

  final String emoji;
  final Color background;
  final Color border;
}

FoodVisualSpec resolveFoodVisual(
  String name, {
  String? brand,
  String? foodGroup,
}) {
  final raw = _normalize('$name ${brand ?? ''}');
  final padded = ' $raw ';
  final words = raw
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toSet();
  final group = _normalize(foodGroup ?? '');

  bool hasWord(List<String> keys) {
    for (final key in keys) {
      if (key.contains(' ')) {
        if (padded.contains(' $key ')) return true;
      } else {
        if (words.contains(key)) return true;
        // Also match regular Spanish plurals (e.g. fresa -> fresas, limon -> limones)
        if (words.contains('${key}s') || words.contains('${key}es')) return true;
      }
    }
    return false;
  }

  // --- Prepared dishes & bakery (checked before generic ingredients) ---
  if (hasWord(['hamburguesa', 'burger'])) {
    return const FoodVisualSpec(
      emoji: '🍔',
      background: Color(0xFFFFF2E2),
      border: Color(0xFFF2D4AF),
    );
  }
  if (hasWord(['pizza'])) {
    return const FoodVisualSpec(
      emoji: '🍕',
      background: Color(0xFFFFF1E4),
      border: Color(0xFFF4CFAF),
    );
  }
  if (hasWord(['sandwich', 'sanguche', 'triple', 'wrap', 'panini'])) {
    return const FoodVisualSpec(
      emoji: '🥪',
      background: Color(0xFFFAF3E6),
      border: Color(0xFFEAD9BA),
    );
  }
  if (hasWord(['empanada', 'gyoza', 'wantan', 'tequeno'])) {
    return const FoodVisualSpec(
      emoji: '🥟',
      background: Color(0xFFFAF2E4),
      border: Color(0xFFE9D5B5),
    );
  }
  if (hasWord(['tamal', 'humita', 'juane', 'burrito'])) {
    return const FoodVisualSpec(
      emoji: '🫔',
      background: Color(0xFFF7F4E4),
      border: Color(0xFFE2DBB3),
    );
  }
  if (hasWord(['taco', 'fajita'])) {
    return const FoodVisualSpec(
      emoji: '🌮',
      background: Color(0xFFFFF4E0),
      border: Color(0xFFF2D7A5),
    );
  }
  if (hasWord(['ensalada', 'salad'])) {
    return const FoodVisualSpec(
      emoji: '🥗',
      background: Color(0xFFEAF6EC),
      border: Color(0xFFC8E6CE),
    );
  }
  if (hasWord([
    'sopa',
    'caldo',
    'aguadito',
    'chupe',
    'menestron',
    'guiso',
    'estofado',
    'locro',
    'carapulcra',
    'cazuela',
    'seco de',
  ])) {
    return const FoodVisualSpec(
      emoji: '🍲',
      background: Color(0xFFFCF2E8),
      border: Color(0xFFEFD6BC),
    );
  }

  // --- Drinks & supplements ---
  if (hasWord(['cafe', 'coffee', 'espresso', 'capuchino', 'latte', 'moka'])) {
    return const FoodVisualSpec(
      emoji: '☕',
      background: Color(0xFFF4EFEA),
      border: Color(0xFFDECFC2),
    );
  }
  if (hasWord([
    'te',
    'infusion',
    'manzanilla',
    'anis',
    'mate',
    'tea',
    'emoliente',
    'hierba luisa',
    'muña',
    'muna',
    'tilo',
    'cedron',
  ])) {
    return const FoodVisualSpec(
      emoji: '🍵',
      background: Color(0xFFEBF5EB),
      border: Color(0xFFCCE4CC),
    );
  }
  if (hasWord(['cerveza', 'beer', 'chicha de jora'])) {
    return const FoodVisualSpec(
      emoji: '🍺',
      background: Color(0xFFFFF6DF),
      border: Color(0xFFF1DA9F),
    );
  }
  if (hasWord(['vino', 'wine', 'pisco', 'ron', 'whisky', 'licor'])) {
    return const FoodVisualSpec(
      emoji: '🍷',
      background: Color(0xFFF9EBF0),
      border: Color(0xFFE8C5D1),
    );
  }
  if (hasWord([
    'jugo',
    'batido',
    'smoothie',
    'whey',
    'proteina',
    'shake',
    'nectar',
    'refresco',
    'gaseosa',
    'chicha morada',
    'limonada',
    'maracuyada',
    'extracto',
    'bebida',
  ])) {
    return const FoodVisualSpec(
      emoji: '🥤',
      background: Color(0xFFEDF4FA),
      border: Color(0xFFCDE0F0),
    );
  }
  if (hasWord(['agua', 'water'])) {
    return const FoodVisualSpec(
      emoji: '💧',
      background: Color(0xFFEAF5FC),
      border: Color(0xFFC4E1F5),
    );
  }
  if (hasWord(['vitamina', 'creatina', 'suplemento', 'magnesio', 'omega'])) {
    return const FoodVisualSpec(
      emoji: '💊',
      background: Color(0xFFEFF3FA),
      border: Color(0xFFD0DCF0),
    );
  }

  // --- Sweets & desserts ---
  if (hasWord(['chocolate', 'cacao', 'cocoa', 'brownie'])) {
    return const FoodVisualSpec(
      emoji: '🍫',
      background: Color(0xFFF4ECE8),
      border: Color(0xFFDDC7BC),
    );
  }
  if (hasWord(['helado', 'ice cream', 'sorbete', 'paleta'])) {
    return const FoodVisualSpec(
      emoji: '🍨',
      background: Color(0xFFFCEEF4),
      border: Color(0xFFF1CBD9),
    );
  }
  if (hasWord([
    'torta',
    'pastel',
    'queque',
    'keke',
    'pie',
    'cheesecake',
    'mazamorra',
    'flan',
    'budin',
    'turron',
  ])) {
    return const FoodVisualSpec(
      emoji: '🍰',
      background: Color(0xFFFDF0F2),
      border: Color(0xFFF3CED5),
    );
  }
  if (hasWord(['galleta', 'wafer', 'cookie', 'barquillo', 'alfajor'])) {
    return const FoodVisualSpec(
      emoji: '🍪',
      background: Color(0xFFFAF1E4),
      border: Color(0xFFE9D2B3),
    );
  }
  if (hasWord(['dona', 'picaron', 'churro', 'rosquilla'])) {
    return const FoodVisualSpec(
      emoji: '🍩',
      background: Color(0xFFFCEFE8),
      border: Color(0xFFEFD0C0),
    );
  }
  if (hasWord([
    'miel',
    'honey',
    'azucar',
    'panela',
    'chancaca',
    'mermelada',
    'manjar',
    'algarrobina',
    'jarabe',
    'melaza',
  ])) {
    return const FoodVisualSpec(
      emoji: '🍯',
      background: Color(0xFFFFF6DF),
      border: Color(0xFFF2DAA0),
    );
  }

  // --- Dairy & fats ---
  if (hasWord(['yogur', 'yogurt'])) {
    return const FoodVisualSpec(
      emoji: '🥣',
      background: Color(0xFFF2F6FA),
      border: Color(0xFFD4E2F0),
    );
  }
  if (hasWord(['queso', 'cheese', 'requeson', 'ricotta', 'mozzarella', 'parmesano'])) {
    return const FoodVisualSpec(
      emoji: '🧀',
      background: Color(0xFFFFF8DF),
      border: Color(0xFFF3E0A0),
    );
  }
  if (hasWord(['mantequilla', 'margarina', 'butter', 'ghee', 'manteca'])) {
    return const FoodVisualSpec(
      emoji: '🧈',
      background: Color(0xFFFFF8E1),
      border: Color(0xFFF2E0A6),
    );
  }
  if (hasWord(['leche', 'milk', 'lacteo'])) {
    return const FoodVisualSpec(
      emoji: '🥛',
      background: Color(0xFFF0F5FA),
      border: Color(0xFFD2E1F0),
    );
  }
  if (hasWord(['aceituna', 'oliva', 'aceite', 'oil'])) {
    return const FoodVisualSpec(
      emoji: '🫒',
      background: Color(0xFFF3F7E8),
      border: Color(0xFFD8E4BC),
    );
  }

  // --- Fruits ---
  if (hasWord(['palta', 'aguacate', 'avocado'])) {
    return const FoodVisualSpec(
      emoji: '🥑',
      background: Color(0xFFEAF6EA),
      border: Color(0xFFCDE6CE),
    );
  }
  if (hasWord(['platano', 'banana', 'banano', 'bellaco', 'maduro', 'inguiri'])) {
    return const FoodVisualSpec(
      emoji: '🍌',
      background: Color(0xFFFFF8E1),
      border: Color(0xFFF3E2A9),
    );
  }
  if (hasWord(['mango', 'papaya', 'lucuma', 'mamey', 'maranon', 'aguaje'])) {
    return const FoodVisualSpec(
      emoji: '🥭',
      background: Color(0xFFFFF2E2),
      border: Color(0xFFF5D8B3),
    );
  }
  if (hasWord(['durazno', 'melocoton', 'blanquillo', 'damasco', 'albaricoque', 'nectarina'])) {
    return const FoodVisualSpec(
      emoji: '🍑',
      background: Color(0xFFFFF0E8),
      border: Color(0xFFF5CEBC),
    );
  }
  if (hasWord(['cereza', 'guinda', 'camu', 'acerola', 'ciruela'])) {
    return const FoodVisualSpec(
      emoji: '🍒',
      background: Color(0xFFFCEBF0),
      border: Color(0xFFF2C2D0),
    );
  }
  if (hasWord(['mandarina', 'naranja', 'toronja', 'tangerina', 'pomelo', 'orange', 'tangelo', 'aguaymanto', 'granadilla', 'nispero'])) {
    return const FoodVisualSpec(
      emoji: '🍊',
      background: Color(0xFFFFF1E0),
      border: Color(0xFFF6D4AE),
    );
  }
  if (hasWord(['manzana', 'apple', 'membrillo'])) {
    final green = hasWord(['verde', 'delicia']);
    return FoodVisualSpec(
      emoji: green ? '🍏' : '🍎',
      background: green ? const Color(0xFFEDF7E8) : const Color(0xFFFDECEC),
      border: green ? const Color(0xFFCDE5C1) : const Color(0xFFF5C9C9),
    );
  }
  if (hasWord(['pera', 'pear', 'guayaba', 'chirimoya', 'guanabana', 'pacae'])) {
    return const FoodVisualSpec(
      emoji: '🍐',
      background: Color(0xFFF1F7E4),
      border: Color(0xFFD6E6B8),
    );
  }
  if (hasWord(['arandano', 'blueberry', 'mora', 'zarzamora', 'sauco'])) {
    return const FoodVisualSpec(
      emoji: '🫐',
      background: Color(0xFFEEF1FA),
      border: Color(0xFFCCD4EE),
    );
  }
  if (hasWord(['fresa', 'frutilla', 'frambuesa', 'berry'])) {
    return const FoodVisualSpec(
      emoji: '🍓',
      background: Color(0xFFFDEBF0),
      border: Color(0xFFF4C4D1),
    );
  }
  if (hasWord(['pina', 'pineapple'])) {
    return const FoodVisualSpec(
      emoji: '🍍',
      background: Color(0xFFFFF7DC),
      border: Color(0xFFF2DF9B),
    );
  }
  if (hasWord(['sandia', 'watermelon'])) {
    return const FoodVisualSpec(
      emoji: '🍉',
      background: Color(0xFFFDECEF),
      border: Color(0xFFF4C5CE),
    );
  }
  if (hasWord(['melon', 'pepino dulce'])) {
    return const FoodVisualSpec(
      emoji: '🍈',
      background: Color(0xFFF2F8E8),
      border: Color(0xFFD5E6BC),
    );
  }
  if (hasWord(['uva', 'grape', 'pasa', 'higo'])) {
    return const FoodVisualSpec(
      emoji: '🍇',
      background: Color(0xFFF3EEFA),
      border: Color(0xFFDACBEF),
    );
  }
  if (hasWord(['limon', 'lima', 'lemon', 'maracuya', 'tumbo', 'carambola', 'cocona'])) {
    return const FoodVisualSpec(
      emoji: '🍋',
      background: Color(0xFFFFFAE0),
      border: Color(0xFFF2E69D),
    );
  }
  if (hasWord(['kiwi']) || (hasWord(['tuna']) && !group.contains('pescado'))) {
    return const FoodVisualSpec(
      emoji: '🥝',
      background: Color(0xFFECF7E8),
      border: Color(0xFFCDE6C4),
    );
  }
  if (hasWord(['coco', 'coconut', 'pijuayo'])) {
    return const FoodVisualSpec(
      emoji: '🥥',
      background: Color(0xFFF5F1EB),
      border: Color(0xFFE0D6C8),
    );
  }

  // --- Tubers & roots ---
  if (hasWord(['camote', 'boniato', 'sweet potato', 'batata'])) {
    return const FoodVisualSpec(
      emoji: '🍠',
      background: Color(0xFFFBEDE8),
      border: Color(0xFFECCAC0),
    );
  }
  if (hasWord([
    'papa',
    'patata',
    'potato',
    'yuca',
    'olluco',
    'oca',
    'mashua',
    'arracacha',
    'maca',
    'chuno',
    'tunta',
    'pituca',
    'yacon',
    'uncucha',
  ])) {
    return const FoodVisualSpec(
      emoji: '🥔',
      background: Color(0xFFF7F2E7),
      border: Color(0xFFE5DAC2),
    );
  }
  if (hasWord(['kion', 'jengibre', 'ginger', 'curcuma', 'palillo'])) {
    return const FoodVisualSpec(
      emoji: '🫚',
      background: Color(0xFFFAF3E4),
      border: Color(0xFFE8D7B0),
    );
  }

  // --- Vegetables & herbs ---
  if (hasWord(['tomate', 'tomato', 'jitomate'])) {
    return const FoodVisualSpec(
      emoji: '🍅',
      background: Color(0xFFFDECE9),
      border: Color(0xFFF4C6BD),
    );
  }
  if (hasWord(['zanahoria', 'carrot'])) {
    return const FoodVisualSpec(
      emoji: '🥕',
      background: Color(0xFFFFF1E4),
      border: Color(0xFFF5D3B3),
    );
  }
  if (hasWord(['brocoli', 'broccoli', 'coliflor'])) {
    return const FoodVisualSpec(
      emoji: '🥦',
      background: Color(0xFFEAF6EC),
      border: Color(0xFFC8E6CE),
    );
  }
  if (hasWord(['pepino', 'pepinillo', 'cucumber', 'calabacin', 'zucchini', 'zapallito', 'caigua'])) {
    return const FoodVisualSpec(
      emoji: '🥒',
      background: Color(0xFFEBF6EC),
      border: Color(0xFFC7E6CC),
    );
  }
  if (hasWord(['zapallo', 'calabaza', 'macre', 'loche', 'pumpkin'])) {
    return const FoodVisualSpec(
      emoji: '🎃',
      background: Color(0xFFFFF2E2),
      border: Color(0xFFF3D4AE),
    );
  }
  if (hasWord(['berenjena', 'eggplant', 'betarraga', 'remolacha'])) {
    return const FoodVisualSpec(
      emoji: '🍆',
      background: Color(0xFFF5EEF8),
      border: Color(0xFFDCC9E6),
    );
  }
  if (hasWord(['pimiento', 'morron', 'pimenton'])) {
    return const FoodVisualSpec(
      emoji: '🫑',
      background: Color(0xFFEBF6EC),
      border: Color(0xFFC7E6CA),
    );
  }
  if (hasWord(['aji', 'rocoto', 'chile', 'guindilla', 'charapita', 'limo', 'mirasol', 'panca'])) {
    return const FoodVisualSpec(
      emoji: '🌶️',
      background: Color(0xFFFDECEB),
      border: Color(0xFFF4C6C3),
    );
  }
  if (hasWord(['ajo', 'garlic'])) {
    return const FoodVisualSpec(
      emoji: '🧄',
      background: Color(0xFFF7F5F2),
      border: Color(0xFFE2DDD6),
    );
  }
  if (hasWord(['cebolla', 'onion', 'poro', 'puerro', 'cebollita'])) {
    return const FoodVisualSpec(
      emoji: '🧅',
      background: Color(0xFFF6F1F7),
      border: Color(0xFFE1D2E4),
    );
  }
  if (hasWord(['choclo', 'maiz', 'corn', 'cancha', 'mote', 'maicena', 'polenta'])) {
    return const FoodVisualSpec(
      emoji: '🌽',
      background: Color(0xFFFFF8DF),
      border: Color(0xFFF1E0A1),
    );
  }
  if (hasWord(['champinon', 'hongo', 'seta', 'mushroom', 'callampa'])) {
    return const FoodVisualSpec(
      emoji: '🍄',
      background: Color(0xFFF6F1EB),
      border: Color(0xFFE2D4C5),
    );
  }
  if (hasWord([
    'espinaca',
    'lechuga',
    'acelga',
    'apio',
    'albahaca',
    'culantro',
    'cilantro',
    'perejil',
    'huacatay',
    'col',
    'repollo',
    'berro',
    'rucula',
    'esparrago',
    'alcachofa',
    'vainita',
    'nabo',
    'rabano',
    'rabanito',
    'verdura',
    'vegetal',
    'hortaliza',
    'yuyo',
    'cochayuyo',
  ])) {
    return const FoodVisualSpec(
      emoji: '🥬',
      background: Color(0xFFEBF6EC),
      border: Color(0xFFCAE6CD),
    );
  }

  // --- Proteins: poultry, seafood, eggs, meats ---
  if (hasWord(['huevo', 'clara', 'yema', 'egg', 'codorniz'])) {
    return const FoodVisualSpec(
      emoji: '🥚',
      background: Color(0xFFFFF8E8),
      border: Color(0xFFF0DFB7),
    );
  }
  if (hasWord(['pollo', 'pavo', 'pechuga', 'gallina', 'pato', 'chicken', 'turkey', 'alita', 'pierna'])) {
    return const FoodVisualSpec(
      emoji: '🍗',
      background: Color(0xFFFCF1E6),
      border: Color(0xFFF0D3B7),
    );
  }
  if (hasWord(['camaron', 'langostino', 'shrimp', 'cangrejo', 'jaiba'])) {
    return const FoodVisualSpec(
      emoji: '🦐',
      background: Color(0xFFFDEEE8),
      border: Color(0xFFF3CFC1),
    );
  }
  if (hasWord(['pulpo', 'calamar', 'pota', 'squid', 'octopus'])) {
    return const FoodVisualSpec(
      emoji: '🦑',
      background: Color(0xFFFCEEF2),
      border: Color(0xFFEFCCD6),
    );
  }
  if (hasWord(['concha', 'choro', 'almeja', 'ostra', 'marisco', 'mejillon', 'caracol'])) {
    return const FoodVisualSpec(
      emoji: '🦪',
      background: Color(0xFFEEF4F8),
      border: Color(0xFFCEDEE9),
    );
  }
  if (hasWord([
    'salmon',
    'pescado',
    'atun',
    'trucha',
    'bonito',
    'caballa',
    'jurel',
    'anchoveta',
    'merluza',
    'ceviche',
    'cebiche',
    'corvina',
    'cojinova',
    'lenguado',
    'paiche',
    'tilapia',
    'pejerrey',
    'sardina',
    'lisa',
    'perico',
    'tollo',
    'raya',
    'cabrilla',
    'chita',
    'fish',
    'tuna',
  ])) {
    return const FoodVisualSpec(
      emoji: '🐟',
      background: Color(0xFFEAF4FB),
      border: Color(0xFFC5DFF2),
    );
  }
  if (hasWord(['salchicha', 'hot dog', 'hotdog', 'chorizo', 'embutido', 'morcilla'])) {
    return const FoodVisualSpec(
      emoji: '🌭',
      background: Color(0xFFFCEEE8),
      border: Color(0xFFF0CCC0),
    );
  }
  if (hasWord(['cerdo', 'chancho', 'jamon', 'jamonada', 'tocino', 'chicharron', 'pork', 'bacon'])) {
    return const FoodVisualSpec(
      emoji: '🥓',
      background: Color(0xFFFCEEEB),
      border: Color(0xFFF0CCC4),
    );
  }
  if (hasWord([
    'carne',
    'res',
    'vacuno',
    'lomo',
    'bistec',
    'beef',
    'steak',
    'higado',
    'sangrecita',
    'corazon',
    'anticucho',
    'mondongo',
    'cordero',
    'ovino',
    'alpaca',
    'cuy',
    'conejo',
    'charqui',
    'chalona',
    'cecina',
    'molida',
  ])) {
    return const FoodVisualSpec(
      emoji: '🥩',
      background: Color(0xFFFBECEB),
      border: Color(0xFFEFC6C3),
    );
  }

  // --- Grains, legumes, pasta & breads ---
  if (hasWord(['arroz', 'rice'])) {
    return const FoodVisualSpec(
      emoji: '🍚',
      background: Color(0xFFF4F6F4),
      border: Color(0xFFDCE3DD),
    );
  }
  if (hasWord([
    'quinua',
    'quinoa',
    'kiwicha',
    'canihua',
    'kaniwa',
    'amaranto',
    'trigo',
    'cebada',
    'centeno',
    'mijo',
    'moron',
    'machica',
    'afrecho',
    'salvado',
    'harina',
    'semola',
    'cuscus',
  ])) {
    return const FoodVisualSpec(
      emoji: '🌾',
      background: Color(0xFFFAF5E8),
      border: Color(0xFFE7DAB9),
    );
  }
  if (hasWord([
    'lenteja',
    'frijol',
    'frejol',
    'garbanzo',
    'pallar',
    'haba',
    'alverja',
    'arveja',
    'tarwi',
    'chocho',
    'soya',
    'soja',
    'tofu',
    'menestra',
    'zarandaja',
    'castilla',
    'canario',
    'panamito',
    'bean',
    'lentil',
  ])) {
    return const FoodVisualSpec(
      emoji: '🫘',
      background: Color(0xFFF5EFE9),
      border: Color(0xFFE0D2C4),
    );
  }
  if (hasWord(['avena', 'cereal', 'granola', 'oat', 'muesli', 'corn flakes'])) {
    return const FoodVisualSpec(
      emoji: '🥣',
      background: Color(0xFFF3F6F1),
      border: Color(0xFFD8E3D4),
    );
  }
  if (hasWord(['pasta', 'fideo', 'tallarin', 'espagueti', 'macarron', 'raviol', 'lasana', 'noqui'])) {
    return const FoodVisualSpec(
      emoji: '🍝',
      background: Color(0xFFFFF3E4),
      border: Color(0xFFF3D5B1),
    );
  }
  if (hasWord(['croissant', 'cachito', 'medialuna'])) {
    return const FoodVisualSpec(
      emoji: '🥐',
      background: Color(0xFFFAF2E4),
      border: Color(0xFFEAD4B2),
    );
  }
  if (hasWord(['baguette', 'ciabatta', 'frances'])) {
    return const FoodVisualSpec(
      emoji: '🥖',
      background: Color(0xFFFAF2E6),
      border: Color(0xFFEAD6B8),
    );
  }
  if (hasWord(['pan', 'tostada', 'bizcocho', 'chancay', 'bollo', 'paneton', 'bread', 'toast', 'molde', 'integral'])) {
    return const FoodVisualSpec(
      emoji: '🍞',
      background: Color(0xFFFAF2E6),
      border: Color(0xFFEAD6B8),
    );
  }

  // --- Nuts & seeds ---
  if (hasWord([
    'mani',
    'almendra',
    'nuez',
    'nueces',
    'pecana',
    'castana',
    'cashew',
    'maranon',
    'pistacho',
    'avellana',
    'chia',
    'linaza',
    'ajonjoli',
    'sesamo',
    'girasol',
    'semilla',
    'sacha inchi',
    'nut',
  ])) {
    return const FoodVisualSpec(
      emoji: '🥜',
      background: Color(0xFFF7F1E7),
      border: Color(0xFFE4D5BC),
    );
  }

  // --- Category fallback using official foodGroup when available ---
  if (group.contains('fruta')) {
    return const FoodVisualSpec(
      emoji: '🍏',
      background: Color(0xFFEDF7E8),
      border: Color(0xFFCDE5C1),
    );
  }
  if (group.contains('verdura') || group.contains('hortaliza')) {
    return const FoodVisualSpec(
      emoji: '🥬',
      background: Color(0xFFEBF6EC),
      border: Color(0xFFCAE6CD),
    );
  }
  if (group.contains('tuberculo') || group.contains('raic')) {
    return const FoodVisualSpec(
      emoji: '🥔',
      background: Color(0xFFF7F2E7),
      border: Color(0xFFE5DAC2),
    );
  }
  if (group.contains('pescado') || group.contains('marisco')) {
    return const FoodVisualSpec(
      emoji: '🐟',
      background: Color(0xFFEAF4FB),
      border: Color(0xFFC5DFF2),
    );
  }
  if (group.contains('carne')) {
    return const FoodVisualSpec(
      emoji: '🥩',
      background: Color(0xFFFBECEB),
      border: Color(0xFFEFC6C3),
    );
  }
  if (group.contains('huevo')) {
    return const FoodVisualSpec(
      emoji: '🥚',
      background: Color(0xFFFFF8E8),
      border: Color(0xFFF0DFB7),
    );
  }
  if (group.contains('leche')) {
    return const FoodVisualSpec(
      emoji: '🥛',
      background: Color(0xFFF0F5FA),
      border: Color(0xFFD2E1F0),
    );
  }
  if (group.contains('leguminosa')) {
    return const FoodVisualSpec(
      emoji: '🫘',
      background: Color(0xFFF5EFE9),
      border: Color(0xFFE0D2C4),
    );
  }
  if (group.contains('cereal')) {
    return const FoodVisualSpec(
      emoji: '🌾',
      background: Color(0xFFFAF5E8),
      border: Color(0xFFE7DAB9),
    );
  }
  if (group.contains('grasa') || group.contains('aceite')) {
    return const FoodVisualSpec(
      emoji: '🫒',
      background: Color(0xFFF3F7E8),
      border: Color(0xFFD8E4BC),
    );
  }
  if (group.contains('bebida')) {
    return const FoodVisualSpec(
      emoji: '🥤',
      background: Color(0xFFEDF4FA),
      border: Color(0xFFCDE0F0),
    );
  }
  if (group.contains('azucar')) {
    return const FoodVisualSpec(
      emoji: '🍯',
      background: Color(0xFFFFF6DF),
      border: Color(0xFFF2DAA0),
    );
  }
  if (group.contains('infantil')) {
    return const FoodVisualSpec(
      emoji: '🥣',
      background: Color(0xFFF3F6F1),
      border: Color(0xFFD8E3D4),
    );
  }

  return const FoodVisualSpec(
    emoji: '🍽️',
    background: Color(0xFFF1F5F2),
    border: Color(0xFFDCE6DF),
  );
}

String _normalize(String input) {
  return input
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');
}

class FoodVisualBadge extends StatelessWidget {
  const FoodVisualBadge({
    super.key,
    required this.name,
    this.brand,
    this.foodGroup,
    this.imageUrl,
    this.size = 44,
    this.circular = true,
  });

  final String name;
  final String? brand;
  final String? foodGroup;
  final String? imageUrl;
  final double size;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final spec = resolveFoodVisual(name, brand: brand, foodGroup: foodGroup);
    final radius = circular
        ? BorderRadius.circular(size)
        : BorderRadius.circular(size * 0.28);

    Widget fallback() => Center(
      child: Text(
        spec.emoji,
        style: TextStyle(fontSize: size * 0.52, height: 1.0),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: spec.background,
        borderRadius: radius,
        border: Border.all(color: spec.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: (imageUrl != null && imageUrl!.trim().isNotEmpty)
          ? Image.network(
              imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback(),
            )
          : fallback(),
    );
  }
}
