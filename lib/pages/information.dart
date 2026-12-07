import 'package:flutter/material.dart';
import 'package:a_dysfagie/models/card_template.dart';

class Information extends StatelessWidget {
  const Information({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal[100],
      appBar: AppBar(
        backgroundColor: Colors.teal[700],
        title: Text('Informace o Dysfagii', style: TextStyle(color: Colors.white, fontSize: 28),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          InfoCard(
              title: 'Fyziologie polykání',
              htmlPath: 'assets/html/1_fyziologie_polykani.html'),
          InfoCard(
              title: 'Nervy a struktury polykání',
              htmlPath: 'assets/html/2_nervy_polykani.html'),
          InfoCard(
              title: 'Správné a nesprávné polykání',
              htmlPath: 'assets/html/3_spravne_nespravne_polykani.html'),
          InfoCard(
              title: 'Režimová opatření',
              htmlPath: 'assets/html/4_rezimova_opatreni.html'),
          InfoCard(
              title: 'Posturální techniky',
              htmlPath: 'assets/html/5_posturalni_techniky.html'),
          InfoCard(
              title: 'Zdroje',
              htmlPath: 'assets/html/6_zdroje.html'),
        ],
      ),
    );
  }
}
