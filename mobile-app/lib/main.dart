import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

/*
  SUPABASE KURULUM NOTLARI (SQL Editor'de çalıştırılacak komutlar):

  -- 1. Ürünler tablosu için politikalar:
  CREATE POLICY "Ekleme İzni" ON public.urunler FOR INSERT WITH CHECK (true);
  CREATE POLICY "Okuma İzni" ON public.urunler FOR SELECT USING (true);
  CREATE POLICY "Güncelleme İzni" ON public.urunler FOR UPDATE USING (true);
  CREATE POLICY "Silme İzni" ON public.urunler FOR DELETE USING (true);

  -- 2. Storage (urun-resimleri bucket'ı) için politikalar:
  CREATE POLICY "Resim Yükleme İzni" ON storage.objects FOR INSERT WITH CHECK (bucket_id = 'urun-resimleri');
  CREATE POLICY "Resim Okuma İzni" ON storage.objects FOR SELECT USING (bucket_id = 'urun-resimleri');
  CREATE POLICY "Resim Silme İzni" ON storage.objects FOR DELETE USING (bucket_id = 'urun-resimleri');
*/

// --- CONFIG ---
const String SUPABASE_URL = "https://atgmkqjlgremodizgrwj.supabase.co";
const String SUPABASE_ANON_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImF0Z21rcWpsZ3JlbW9kaXpncndqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjkwODIzMzUsImV4cCI6MjA4NDY1ODMzNX0.Nzw4XAQTNIaeqKltO0ailB5oG1TBydaiTfQiRP5PMe0";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: SUPABASE_URL, anonKey: SUPABASE_ANON_KEY);
  runApp(const StokApp());
}

class StokApp extends StatelessWidget {
  const StokApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'İşletme Stok Paneli',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const AnaPanel(),
    );
  }
}

// Hata düzeltildi: AnaPanel artık createState metoduna sahip düzgün bir StatefulWidget
class AnaPanel extends StatefulWidget {
  const AnaPanel({super.key});

  @override
  State<AnaPanel> createState() => _AnaPanelState();
}

class _AnaPanelState extends State<AnaPanel> {
  int _currentIndex = 0;

  Widget _getPage() {
    if (_currentIndex == 0) return const StokListesiSayfasi();
    return const UrunFormSayfasi();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _getPage(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Stoklar'),
          NavigationDestination(icon: Icon(Icons.add_box), label: 'Yeni Ürün'),
        ],
      ),
    );
  }
}

// --- 1. SAYFA: STOK LİSTESİ ---
class StokListesiSayfasi extends StatefulWidget {
  const StokListesiSayfasi({super.key});

  @override
  State<StokListesiSayfasi> createState() => _StokListesiSayfasiState();
}

class _StokListesiSayfasiState extends State<StokListesiSayfasi> {
  final supabase = Supabase.instance.client;
  List<dynamic> _urunler = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _urunleriGetir();
  }

  Future<void> _urunleriGetir() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final data = await supabase.from('urunler').select().order('olusturma_tarihi', ascending: false);
      if (mounted) setState(() => _urunler = data);
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getThumbnail(dynamic resimData) {
    if (resimData == null || resimData.toString().isEmpty) return 'https://via.placeholder.com/150';
    try {
      final decoded = jsonDecode(resimData.toString());
      if (decoded is List && decoded.isNotEmpty) return decoded[0].toString();
    } catch (_) {
      return resimData.toString();
    }
    return 'https://via.placeholder.com/150';
  }

  Future<void> _silmeOnayiGoster(dynamic urun) async {
    final String id = urun['urun_id'];
    final String isim = urun['display_baslik'];
    final dynamic resimData = urun['resim_url'];

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ürünü Sil?'),
        content: Text('"$isim" isimli ürünü ve tüm fotoğraflarını Supabase üzerinden tamamen silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _urunSil(id, resimData);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Evet, Her Şeyi Sil'),
          ),
        ],
      ),
    );
  }

  Future<void> _urunSil(String id, dynamic rawResimData) async {
    setState(() => _isLoading = true);
    try {
      if (rawResimData != null && rawResimData.toString().isNotEmpty) {
        List<String> urls = [];
        try {
          final decoded = jsonDecode(rawResimData.toString());
          if (decoded is List) urls = List<String>.from(decoded);
          else urls = [rawResimData.toString()];
        } catch (_) {
          urls = [rawResimData.toString()];
        }

        List<String> pathsToRemove = [];
        for (var url in urls) {
          if (url.contains('urun-resimleri/')) {
            final split = url.split('urun-resimleri/');
            if (split.length > 1) {
              pathsToRemove.add(split[1]);
            }
          }
        }

        if (pathsToRemove.isNotEmpty) {
          await supabase.storage.from('urun-resimleri').remove(pathsToRemove);
        }
      }

      await supabase.from('urunler').delete().eq('urun_id', id);
      _urunleriGetir();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Silme hatası: $e')));
      _urunleriGetir();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Mevcut Stoklar'),
          centerTitle: true,
          actions: [IconButton(onPressed: _urunleriGetir, icon: const Icon(Icons.refresh))]
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _urunler.isEmpty
          ? const Center(child: Text("Henüz ürün eklenmemiş."))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _urunler.length,
        itemBuilder: (context, index) {
          final urun = _urunler[index];
          return Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: Colors.grey.shade200)),
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                    _getThumbnail(urun['resim_url']),
                    width: 50, height: 50,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.image, color: Colors.grey)
                ),
              ),
              title: Text(urun['display_baslik'], style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Stok: ${urun['stok_miktari']} | ₺${urun['fiyat']}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (context) => UrunFormSayfasi(mevcutUrun: urun))).then((_) => _urunleriGetir());
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _silmeOnayiGoster(urun),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// --- 2. SAYFA: ÜRÜN EKLEME / DÜZENLEME FORMU ---
class UrunFormSayfasi extends StatefulWidget {
  final Map<String, dynamic>? mevcutUrun;
  const UrunFormSayfasi({super.key, this.mevcutUrun});

  @override
  State<UrunFormSayfasi> createState() => _UrunFormSayfasiState();
}

class _UrunFormSayfasiState extends State<UrunFormSayfasi> {
  final _formKey = GlobalKey<FormState>();
  final supabase = Supabase.instance.client;
  final _picker = ImagePicker();

  List<File> _newImageFiles = [];
  List<String> _existingImageUrls = [];
  bool _isLoading = false;

  // HATA DURUMLARI (State)
  String? _duplicateIdError;
  String? _priceError;

  final TextEditingController _idController = TextEditingController();
  final TextEditingController _baslikController = TextEditingController();
  final TextEditingController _aciklamaController = TextEditingController();
  final TextEditingController _fiyatController = TextEditingController();
  final TextEditingController _stokController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.mevcutUrun != null) {
      _idController.text = widget.mevcutUrun!['urun_id'];
      _baslikController.text = widget.mevcutUrun!['display_baslik'];
      _aciklamaController.text = widget.mevcutUrun!['display_text'];
      _fiyatController.text = widget.mevcutUrun!['fiyat'].toString();
      _stokController.text = widget.mevcutUrun!['stok_miktari'].toString();

      final rawResim = widget.mevcutUrun!['resim_url'];
      if (rawResim != null && rawResim.toString().isNotEmpty) {
        try {
          final decoded = jsonDecode(rawResim.toString());
          if (decoded is List) {
            _existingImageUrls = List<String>.from(decoded);
          } else {
            _existingImageUrls = [rawResim.toString()];
          }
        } catch (_) {
          _existingImageUrls = [rawResim.toString()];
        }
      }
    }
  }

  Future<void> _fotoSec(ImageSource source) async {
    if ((_newImageFiles.length + _existingImageUrls.length) >= 10) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('En fazla 10 fotoğraf ekleyebilirsiniz.')));
      return;
    }

    final XFile? pickedFile = await _picker.pickImage(source: source, imageQuality: 40);
    if (pickedFile != null) {
      setState(() => _newImageFiles.add(File(pickedFile.path)));
    }
  }

  void _fotoKaldir(int index, bool isExisting) {
    setState(() {
      if (isExisting) {
        _existingImageUrls.removeAt(index);
      } else {
        _newImageFiles.removeAt(index);
      }
    });
  }

  Future<void> _kaydet() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _duplicateIdError = null;
      _priceError = null;
    });

    try {
      List<String> finalUrls = [..._existingImageUrls];

      for (var file in _newImageFiles) {
        final fileName = 'public/${DateTime.now().microsecondsSinceEpoch}.jpg';
        await supabase.storage.from('urun-resimleri').upload(fileName, file);
        final publicUrl = supabase.storage.from('urun-resimleri').getPublicUrl(fileName);
        finalUrls.add(publicUrl);
      }

      String resimUrlValue = finalUrls.isEmpty ? 'https://via.placeholder.com/400' : jsonEncode(finalUrls);

      final urunVerisi = {
        'urun_id': _idController.text,
        'display_baslik': _baslikController.text,
        'display_text': _aciklamaController.text,
        'fiyat': double.tryParse(_fiyatController.text) ?? 0.0,
        'stok_miktari': int.tryParse(_stokController.text) ?? 0,
        'resim_url': resimUrlValue,
      };

      if (widget.mevcutUrun == null) {
        await supabase.from('urunler').insert(urunVerisi);
      } else {
        await supabase.from('urunler').update(urunVerisi).eq('urun_id', widget.mevcutUrun!['urun_id']);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Başarıyla kaydedildi!')));
        if (widget.mevcutUrun != null) Navigator.pop(context);
        else _formuSifirla();
      }
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        setState(() => _duplicateIdError = 'Lütfen diğerlerinden farklı bir kod girin.');
      } else if (e.code == '22003') {
        setState(() => _priceError = 'Fiyat aşımı.');
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sistem Hatası: ${e.message}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _formuSifirla() {
    _idController.clear(); _baslikController.clear(); _aciklamaController.clear();
    _fiyatController.clear(); _stokController.clear();
    setState(() {
      _newImageFiles = [];
      _existingImageUrls = [];
      _duplicateIdError = null;
      _priceError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    bool isEdit = widget.mevcutUrun != null;
    int totalImages = _newImageFiles.length + _existingImageUrls.length;

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Ürünü Düzenle' : 'Yeni Ürün Ekle'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Ürün Fotoğrafları (Maks 10)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 10),

              SizedBox(
                height: 120,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    if (totalImages < 10)
                      Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: GestureDetector(
                          onTap: () => _showPickerOptions(),
                          child: Container(
                            width: 100,
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_a_photo, color: Colors.indigo),
                                SizedBox(height: 4),
                                Text("Foto Ekle", style: TextStyle(fontSize: 12, color: Colors.indigo)),
                              ],
                            ),
                          ),
                        ),
                      ),

                    ...List.generate(_existingImageUrls.length, (index) => _ImageThumbnail(
                      imageUrl: _existingImageUrls[index],
                      onDelete: () => _fotoKaldir(index, true),
                    )),

                    ...List.generate(_newImageFiles.length, (index) => _ImageThumbnail(
                      file: _newImageFiles[index],
                      onDelete: () => _fotoKaldir(index, false),
                    )),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              TextFormField(
                controller: _idController,
                enabled: !isEdit,
                onChanged: (_) {
                  if (_duplicateIdError != null) setState(() => _duplicateIdError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Ürün Kodu / Barkod *',
                  border: const OutlineInputBorder(),
                  errorText: _duplicateIdError,
                ),
                validator: (value) => (value == null || value.isEmpty) ? 'Ürün kodu zorunludur' : null,
              ),
              const SizedBox(height: 15),

              TextFormField(
                controller: _baslikController,
                decoration: const InputDecoration(labelText: 'Ürün Başlığı *', border: OutlineInputBorder()),
                validator: (value) => (value == null || value.isEmpty) ? 'Ürün başlığı zorunludur' : null,
              ),
              const SizedBox(height: 15),

              TextFormField(
                  controller: _aciklamaController,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Açıklama', border: OutlineInputBorder())
              ),
              const SizedBox(height: 15),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                        controller: _fiyatController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) {
                          if (_priceError != null) setState(() => _priceError = null);
                        },
                        decoration: InputDecoration(
                          labelText: 'Fiyat (₺)',
                          border: const OutlineInputBorder(),
                          prefixText: '₺ ',
                          errorText: _priceError,
                        )
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                        controller: _stokController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Stok Adedi', border: OutlineInputBorder())
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _kaydet,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(isEdit ? 'Güncellemeyi Kaydet' : 'Ürünü Sisteme Yükle', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPickerOptions() {
    showModalBottomSheet(context: context, builder: (context) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.camera_alt), title: const Text('Kamera ile Çek'), onTap: () { Navigator.pop(context); _fotoSec(ImageSource.camera); }),
      ListTile(leading: const Icon(Icons.photo_library), title: const Text('Galeriden Seç'), onTap: () { Navigator.pop(context); _fotoSec(ImageSource.gallery); }),
    ])));
  }
}

class _ImageThumbnail extends StatelessWidget {
  final String? imageUrl;
  final File? file;
  final VoidCallback onDelete;

  const _ImageThumbnail({this.imageUrl, this.file, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100,
      margin: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: file != null
                  ? Image.file(file!, fit: BoxFit.cover)
                  : Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
            ),
          ),
          Positioned(
            top: 4, right: 4,
            child: GestureDetector(
              onTap: onDelete,
              child: Container(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.close, size: 20, color: Colors.red),
              ),
            ),
          ),
        ],
      ),
    );
  }
}