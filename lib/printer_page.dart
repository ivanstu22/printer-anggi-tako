import 'package:flutter/material.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class PrinterPage extends StatefulWidget {
  const PrinterPage({Key? key}) : super(key: key);

  @override
  State<PrinterPage> createState() => _PrinterPageState();
}


class _PrinterPageState extends State<PrinterPage> {
  Map<String, Map<String, String>> nameHistory = {};
  final TextEditingController judulController = TextEditingController(text: "ANGGI TAKO");
  final TextEditingController namaController = TextEditingController();
  final TextEditingController unitController = TextEditingController();
  final List<String> lobbyList = ['SIENNA', 'JADE', 'INDIGO', 'CORAL'];
  String? selectedLobby;

  BlueThermalPrinter printer = BlueThermalPrinter.instance;
  List<BluetoothDevice> devices = [];
  BluetoothDevice? selectedDevice;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _getDevices();
    _loadNameHistory();
    namaController.addListener(_onNamaChanged);
  }

  @override
  void dispose() {
    namaController.removeListener(_onNamaChanged);
    super.dispose();
  }

  Future<void> _loadNameHistory() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('nameHistory');
    if (data != null && data.isNotEmpty) {
      final decoded = json.decode(data) as Map<String, dynamic>;
      nameHistory = decoded.map((k, v) => MapEntry(k, Map<String, String>.from(v)));
    }
  }

  Future<void> _saveNameHistory() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(nameHistory);
    await prefs.setString('nameHistory', encoded);
  }

  void _onNamaChanged() {
    final nama = namaController.text.trim();
    if (nameHistory.containsKey(nama)) {
      final data = nameHistory[nama]!;
      setState(() {
        selectedLobby = data['lobby'];
        unitController.text = data['unit'] ?? '';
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

  void printText() async {
    String judul = judulController.text;
    String nama = namaController.text;
    String lobby = selectedLobby ?? '';
    String unit = unitController.text;

    if (selectedDevice == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Pilih printer terlebih dahulu!")),
      );
      return;
    }
  try {
      // Pastikan printer belum terkoneksi
      bool isConnected = await printer.isConnected ?? false;
      if (!isConnected) {
        await printer.connect(selectedDevice!);
        // Tunggu sebentar agar koneksi stabil
        await Future.delayed(const Duration(milliseconds: 500));
      }

      int lineWidthSmall = 32; // Untuk font kecil
      int lineWidthLarge = 16; // Untuk font besar
      String center(String text, [int width = 32]) {
        text = text.toUpperCase();
        if (text.length >= width) return text;
        int pad = ((width - text.length) / 2).floor();
        return ' ' * pad + text + ' ' * (width - text.length - pad);
      }

      // Judul dipecah dua baris: baris 1 (besar), baris 2 (kecil)
      if (judul.isNotEmpty) {
        String judul1 = judul;
        String? judul2;
        if (judul.toUpperCase().contains("ISI")) {
          int idx = judul.toUpperCase().indexOf("ISI");
          judul1 = judul.substring(0, idx).trim();
          judul2 = judul.substring(idx).trim();
        }
        // Baris 1 judul: font besar
        await printer.printCustom(center(judul1, lineWidthLarge), 1, 1); // size 2 = besar
        await Future.delayed(const Duration(milliseconds: 200));
        // Baris 2 judul: font kecil (jika ada)
        if (judul2 != null) {
          await printer.printCustom(center(judul2, lineWidthLarge), 1, 1);
          await Future.delayed(const Duration(milliseconds: 200));
        }
      }
      // Nama optional
      if (nama.isNotEmpty) {
        await printer.printCustom(center(nama, lineWidthLarge), 4, 1); // Nama kecil
        await Future.delayed(const Duration(milliseconds: 200));
      }
      // Lobby dan unit diperbesar
      if (lobby.isNotEmpty) {
        await printer.printCustom(center(lobby, lineWidthLarge), 4, 1); // Lobby besar
        await Future.delayed(const Duration(milliseconds: 200));
      }
      if (unit.isNotEmpty) {
        // Cetak nomor unit dengan size 3 agar lebih besar
        await printer.printCustom(center(unit, lineWidthLarge), 4, 1); // Unit lebih besar
        await Future.delayed(const Duration(milliseconds: 200));
      }
      await printer.printCustom(center('Terima Kasih.', lineWidthLarge), 1, 1); // Ucapan font kecil
      await printer.printNewLine();
      await Future.delayed(const Duration(milliseconds: 300));
      // Disconnect hanya jika sudah connect
      if (await printer.isConnected ?? false) {
        await printer.disconnect();
      }
      // Simpan riwayat nama, lobby, unit
      final namaKey = nama.trim();
      if (namaKey.isNotEmpty && lobby.isNotEmpty && unit.isNotEmpty) {
        nameHistory[namaKey] = {
          'lobby': lobby,
          'unit': unit,
        };
        await _saveNameHistory();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Data telah dikirim ke printer.")),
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
      appBar: AppBar(title: const Text("ANGGI TAKO")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(controller: judulController, decoration: const InputDecoration(labelText: "JUDUL")),
            TextField(controller: namaController, decoration: const InputDecoration(labelText: "NAMA")),
            DropdownButtonFormField<String>(
              value: selectedLobby,
              decoration: const InputDecoration(labelText: "NAMA LOBBY"),
              items: lobbyList.map((lobby) => DropdownMenuItem(
                value: lobby,
                child: Text(lobby),
              )).toList(),
              onChanged: (val) => setState(() => selectedLobby = val),
            ),
            TextField(controller: unitController, decoration: const InputDecoration(labelText: "NOMOR UNIT")),
            const SizedBox(height: 20),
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
              onPressed: printText,
              child: const Text("Print"),
            ),
          ],
        ),
      ),
    );
  }
}
