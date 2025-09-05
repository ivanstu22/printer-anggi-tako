import 'package:flutter/material.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class NotaPrinterPage extends StatefulWidget {
  const NotaPrinterPage({Key? key}) : super(key: key);

  @override
  State<NotaPrinterPage> createState() => _NotaPrinterPageState();
}

class _NotaPrinterPageState extends State<NotaPrinterPage> {
  Map<String, Map<String, String>> barangHistory = {};
  final String judulNota = 'NOTA TRANSAKSI';
  final String rekeningNama = 'BCA a/n Anggi Pratiwi';
  final String rekeningNomor = '5370172856';
  BlueThermalPrinter printer = BlueThermalPrinter.instance;
  List<BluetoothDevice> devices = [];
  BluetoothDevice? selectedDevice;
  bool isLoading = false;

  List<Map<String, String>> items = [];
  final TextEditingController namaBarangController = TextEditingController();
  final TextEditingController jumlahController = TextEditingController();
  final TextEditingController hargaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _getDevices();
    _loadBarangHistory();
    namaBarangController.addListener(_onNamaBarangChanged);
  }

  @override
  void dispose() {
    namaBarangController.removeListener(_onNamaBarangChanged);
    super.dispose();
  }

  Future<void> _loadBarangHistory() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('barangHistory');
    if (data != null && data.isNotEmpty) {
      final decoded = json.decode(data) as Map<String, dynamic>;
      barangHistory = decoded.map((k, v) => MapEntry(k, Map<String, String>.from(v)));
    }
  }

  Future<void> _saveBarangHistory() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(barangHistory);
    await prefs.setString('barangHistory', encoded);
  }

  void _onNamaBarangChanged() {
    final nama = namaBarangController.text.trim();
    if (barangHistory.containsKey(nama)) {
      final data = barangHistory[nama]!;
      setState(() {
        jumlahController.text = data['jumlah'] ?? '';
        hargaController.text = data['harga'] ?? '';
      });
    }
  }

  Future<void> _getDevices() async {
    setState(() { isLoading = true; });
    List<BluetoothDevice> bondedDevices = await printer.getBondedDevices();
    setState(() {
      devices = bondedDevices;
      if (devices.isNotEmpty && !devices.contains(selectedDevice)) {
        selectedDevice = devices[0];
      } else if (devices.isEmpty) {
        selectedDevice = null;
      }
      isLoading = false;
    });
  }

  void addItem() {
    if (namaBarangController.text.isNotEmpty && jumlahController.text.isNotEmpty && hargaController.text.isNotEmpty) {
      setState(() {
        items.add({
          'nama': namaBarangController.text,
          'jumlah': jumlahController.text,
          'harga': hargaController.text,
        });
        // Simpan riwayat barang
        final namaKey = namaBarangController.text.trim();
        barangHistory[namaKey] = {
          'jumlah': jumlahController.text,
          'harga': hargaController.text,
        };
        _saveBarangHistory();
        namaBarangController.clear();
        jumlahController.clear();
        hargaController.clear();
      });
    }
  }

  void printNota() async {
  String judul = judulNota;
    if (selectedDevice == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Pilih printer terlebih dahulu!")),
      );
      return;
    }
    try {
      bool isConnected = await printer.isConnected ?? false;
      if (!isConnected) {
        await printer.connect(selectedDevice!);
        await Future.delayed(const Duration(milliseconds: 500));
      }
      // Header toko dan alamat
      await printer.printCustom('Anggi Tako', 2, 1);
      await printer.printCustom('Apartemen Ayodhya Residence', 1, 1);
      await printer.printCustom('------------------------------', 0, 1);
      // Tanggal dan jam
      final now = DateTime.now();
      final tanggal = "${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      final jam = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
  await printer.printCustom("Tanggal: $tanggal", 0, 0);
  await printer.printCustom("Jam    : $jam", 0, 0);
      await printer.printCustom('------------------------------', 0, 1);
      int totalHarga = 0;
      for (var item in items) {
        String nama = item['nama'] ?? '';
        String jumlah = item['jumlah'] ?? '';
        String harga = item['harga'] ?? '';
        await printer.printCustom(nama, 1, 0);
        await printer.printCustom("$jumlah x Rp$harga", 0, 0);
        int hargaInt = int.tryParse(item['harga'] ?? '0') ?? 0;
        int jumlahInt = int.tryParse(item['jumlah'] ?? '1') ?? 1;
        totalHarga += hargaInt * jumlahInt;
      }
      await printer.printCustom('------------------------------', 0, 1);
      await printer.printCustom("TOTAL: Rp${totalHarga.toString()}", 2, 1);
      await printer.printCustom('------------------------------', 0, 1);
      await printer.printCustom('BCA a/n Anggi Pratiwi', 1, 0);
      await printer.printCustom('5370172856', 1, 0);
      await printer.printCustom('------------------------------', 0, 1);
      await printer.printCustom('Terimakasih', 2, 1);
      await printer.printNewLine();
      await Future.delayed(const Duration(milliseconds: 300));
      if (await printer.isConnected ?? false) {
        await printer.disconnect();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Nota telah dikirim ke printer.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal print: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Printer Nota")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Judul Nota tidak ditampilkan di UI, hanya diprint
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: TextField(controller: namaBarangController, decoration: const InputDecoration(labelText: "Nama Barang"))),
                const SizedBox(width: 8),
                SizedBox(width: 60, child: TextField(controller: jumlahController, decoration: const InputDecoration(labelText: "Jumlah"))),
                const SizedBox(width: 8),
                SizedBox(width: 80, child: TextField(controller: hargaController, decoration: const InputDecoration(labelText: "Harga"))),
                IconButton(onPressed: addItem, icon: const Icon(Icons.add)),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return ListTile(
                          title: Text(item['nama'] ?? ''),
                          subtitle: Text("Jumlah: ${item['jumlah']} | Harga: Rp${item['harga']}") ,
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () {
                              setState(() {
                                items.removeAt(index);
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  // Total harga sebelum cetak
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Builder(
                      builder: (context) {
                        int totalHarga = 0;
                        for (var item in items) {
                          int hargaInt = int.tryParse(item['harga'] ?? '0') ?? 0;
                          int jumlahInt = int.tryParse(item['jumlah'] ?? '1') ?? 1;
                          totalHarga += hargaInt * jumlahInt;
                        }
                        return Text(
                          'TOTAL: Rp$totalHarga',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: DropdownButton<BluetoothDevice>(
                    value: selectedDevice,
                    hint: const Text("Pilih Printer"),
                    isExpanded: true,
                    items: devices.map((d) => DropdownMenuItem(
                      value: d,
                      child: Text(d.name ?? d.address ?? "Unknown"),
                    )).toList(),
                    onChanged: (d) => setState(() => selectedDevice = d),
                  ),
                ),
                IconButton(
                  icon: isLoading
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh),
                  tooltip: "Refresh Printer",
                  onPressed: isLoading ? null : _getDevices,
                ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: printNota,
              child: const Text("Print Nota"),
            ),
          ],
        ),
      ),
    );
  }
}
