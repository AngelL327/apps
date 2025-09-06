import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unahclass/widgets/helper.dart';
import 'package:unahclass/main.dart';
import 'package:provider/provider.dart';

class FuturosPlanPage extends StatefulWidget {
  const FuturosPlanPage({super.key});

  @override
  State<FuturosPlanPage> createState() => _FuturosPlanPageState();
}

class _FuturosPlanPageState extends State<FuturosPlanPage> {
  List<List<Map<String, dynamic>>> futuros = [];
  Map<String, Map<String, String>> horariosSeleccionados = {};
  List<Map<String, dynamic>> noPlanificables = [];
  int miValor = 6;

  @override
  void initState() {
    super.initState();
    _cargarGuardados();
  }

  Future<void> _guardarMiValor() async {
    await context.read<UserPrefs>().setInt("miValor", miValor);
  }

  Future<void> _cargarGuardados() async {
    List<String>? futurosJson = await context.read<UserPrefs>().getStringList(
      "futurosGuardados",
    );
    String? horariosJson = await context.read<UserPrefs>().getString(
      "horariosSeleccionados",
    );

    if (futurosJson != null) {
      setState(() {
        futuros =
            futurosJson
                .map((f) => List<Map<String, dynamic>>.from(json.decode(f)))
                .toList();
      });
    } else {
      _planificarFuturos(); // si no hay guardado, planificar de cero
    }

    if (horariosJson != null) {
      setState(() {
        horariosSeleccionados = Map<String, Map<String, String>>.from(
          (json.decode(horariosJson) as Map).map(
            (k, v) => MapEntry(k, Map<String, String>.from(v)),
          ),
        );
      });
    }
    int? guardado = await context.read<UserPrefs>().getInt("miValor");
    if (guardado != null) {
      setState(() {
        miValor = guardado;
      });
    }
  }

  Future<void> _guardarFuturos() async {
    // Guardar futuros (como JSON string)
    List<String> futurosJson =
        futuros.map((periodo) => json.encode(periodo)).toList();
    await context.read<UserPrefs>().setStringList(
      "futurosGuardados",
      futurosJson,
    );

    // Guardar horarios seleccionados
    await context.read<UserPrefs>().setString(
      "horariosSeleccionados",
      json.encode(horariosSeleccionados),
    );
  }

  Future<void> _planificarFuturos() async {
    final clasesSeleccionadas =
        await context.read<UserPrefs>().getStringList(
          'materiasSeleccionadas',
        ) ??
        [];

    String? carreraString = await context.read<UserPrefs>().getString(
      'carreraSeleccionada',
    );
    if (carreraString == null) return;

    Map<String, dynamic> carrera = json.decode(carreraString);
    List<Map<String, dynamic>> materias = List<Map<String, dynamic>>.from(
      carrera['materias'],
    );

    List<Map<String, dynamic>> pendientes =
        materias
            .where((m) => !clasesSeleccionadas.contains(m['codigo']))
            .toList();

    Set<String> completadas = clasesSeleccionadas.toSet();
    List<List<Map<String, dynamic>>> futurosPlan = [];

    while (pendientes.isNotEmpty) {
      List<Map<String, dynamic>> periodo = [];

      for (int i = 0; i < pendientes.length; i++) {
        if (periodo.length >= miValor) break;

        final m = pendientes[i];
        final requisitoRaw = (m['requisito'] ?? '').toString().trim();

        if (requisitoRaw.isEmpty ||
            requisitoRaw.toLowerCase() == 'ninguno' ||
            requisitoRaw.toLowerCase() == 'ninguna') {
          periodo.add(m);
        } else {
          final requisitos =
              requisitoRaw
                  .replaceAll(RegExp(r'[,/;]'), ' ')
                  .split(' ')
                  .where((r) => r.isNotEmpty)
                  .toList();

          final cumplidos = requisitos.every(completadas.contains);

          if (cumplidos) {
            periodo.add(m);
          }
        }
      }

      if (periodo.isEmpty) break;

      futurosPlan.add(periodo);
      for (var m in periodo) {
        completadas.add(m['codigo']);
        pendientes.remove(m);
      }
    }

    setState(() {
      futuros = futurosPlan;
      noPlanificables = pendientes;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Futuros Planificados',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color.fromARGB(255, 166, 58, 255),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          PopupMenuButton<int>(
            icon: const Icon(Icons.filter_list, color: Colors.white),
            tooltip: "Cambiar número máximo de clases",
            onSelected: (value) {
              setState(() {
                miValor = value;
              });
              _guardarMiValor();
            },
            itemBuilder:
                (context) => List.generate(
                  6,
                  (index) => PopupMenuItem(
                    value: index + 1,
                    child: Text("Máximo ${index + 1} clases"),
                  ),
                ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Recalcular futuros",
            onPressed: () async {
              await _planificarFuturos();
              await _guardarFuturos();
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(10.0),
        child:
            futuros.isEmpty && noPlanificables.isEmpty
                ? const Center(
                  child: Text(
                    "No hay materias planificables.",
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                )
                : ListView(
                  children: [
                    ...futuros.asMap().entries.map((entry) {
                      final index = entry.key;
                      final periodo = entry.value;
                      return Container(
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(
                            255,
                            104,
                            52,
                            187,
                          ), // Fondo de un color suave
                          //const Color.fromARGB(255, 170, 249, 255),
                          borderRadius: BorderRadius.circular(
                            12,
                          ), // Bordes redondeados
                        ),
                        padding: const EdgeInsets.all(8), // Espacio interno
                        margin: const EdgeInsets.symmetric(
                          vertical: 8,
                        ), // Espacio externo
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Periodo ${index + 1}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color.fromARGB(255, 254, 254, 255),
                              ),
                            ),
                            const SizedBox(height: 4),
                            GridView.builder(
                              shrinkWrap:
                                  true, // importante para que funcione dentro de ListView
                              physics:
                                  const NeverScrollableScrollPhysics(), // evita scroll anidado
                              itemCount: periodo.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2, // 2 columnas
                                    crossAxisSpacing: 5,
                                    mainAxisSpacing: 5,
                                    childAspectRatio:
                                        0.9, // ajusta altura de las tarjetas
                                  ),
                              itemBuilder: (context, index) {
                                 return _buildCard(periodo[index]);
                              },
                            ),
                            const SizedBox(height: 25),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> materia) {
    String codigo = materia['codigo'];
    String? inicio = horariosSeleccionados[codigo]?['inicio'];
    String? fin = horariosSeleccionados[codigo]?['fin'];

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      color: const Color.fromARGB(255, 166, 58, 255),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  materia['asignatura'] ?? '',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  'Código: ${materia['codigo']}',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  'Requisito: ${materia['requisito']}',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
                const Spacer(),
                Wrap(
                  spacing: 1,
                  children: [
                    SizedBox(
                      width: 70,
                      child: _buildTimePicker(codigo, "Inicio", inicio),
                    ),
                    SizedBox(
                      width: 70,
                      child: _buildTimePicker(codigo, "Fin", fin),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => _eliminarMateria(codigo),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Función para eliminar materia del futuro
  void _eliminarMateria(String codigo) {
    setState(() {
      for (var periodo in futuros) {
        periodo.removeWhere((m) => m['codigo'] == codigo);
      }
    });
    _guardarFuturos();
  }

  Widget _buildTimePicker(String codigo, String label, String? time) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color.fromARGB(255, 255, 255, 255),
          ),
        ),
        const SizedBox(height: 1),
        DropdownButton<String>(
          value: time != null && _isTimeValid(time) ? time : null,
          hint: const Text('00:00'),
          isExpanded: true,
          items: List.generate(24, (index) {
            String hour = index.toString().padLeft(2, '0');
            return DropdownMenuItem(value: "$hour:00", child: Text("$hour:00"));
          }),
          onChanged: (newTime) {
            String? inicio = horariosSeleccionados[codigo]?['inicio'];
            String? fin = horariosSeleccionados[codigo]?['fin'];

            if (label == "Inicio") {
              _actualizarHorario(codigo, newTime!, fin ?? "");
            } else {
              _actualizarHorario(codigo, inicio ?? "", newTime!);
            }
          },
        ),
      ],
    );
  }

  bool _isTimeValid(String time) {
    return List.generate(
      24,
      (index) => "${index.toString().padLeft(2, '0')}:00",
    ).contains(time);
  }

  void _actualizarHorario(String codigo, String inicio, String fin) {
    setState(() {
      horariosSeleccionados[codigo] = {"inicio": inicio, "fin": fin};
    });

    _verificarConflictos();
  }

  void _verificarConflictos() {
    for (var periodo in futuros) {
      for (int i = 0; i < periodo.length; i++) {
        for (int j = i + 1; j < periodo.length; j++) {
          final m1 = periodo[i];
          final m2 = periodo[j];

          final h1 = horariosSeleccionados[m1['codigo']];
          final h2 = horariosSeleccionados[m2['codigo']];

          if (h1 != null && h2 != null) {
            if (h1['inicio'] == h2['inicio'] && h1['fin'] == h2['fin']) {
              _handleConflict(m1, m2);
            }
          }
        }
      }
    }
  }

  void _handleConflict(Map<String, dynamic> m1, Map<String, dynamic> m2) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Conflicto de Horario"),
            content: Text(
              "Las materias \"${m1['asignatura']}\" y \"${m2['asignatura']}\" tienen el mismo horario. "
              "¿Cuál deseas mantener en este futuro?",
            ),
            actions: [
              // Mantener m1, mover m2
              TextButton(
                onPressed: () {
                  _moverMateria(m2); // 👈 solo muevo la otra
                  Navigator.pop(context);
                },
                child: Text("Mantener ${m1['asignatura']}"),
              ),
              // Mantener m2, mover m1
              TextButton(
                onPressed: () {
                  _moverMateria(m1); // 👈 solo muevo la otra
                  Navigator.pop(context);
                },
                child: Text("Mantener ${m2['asignatura']}"),
              ),
            ],
          ),
    );
  }

  void _empujarDependientes(int futuroIndex, Map<String, dynamic> materiaBase) {
    if (futuroIndex >= futuros.length) return;

    // Buscar materias en el mismo futuro que dependan de la que acabamos de mover
    List<Map<String, dynamic>> dependientes =
        futuros[futuroIndex].where((m) {
          final requisitoRaw = (m['requisito'] ?? '').toString().trim();
          if (requisitoRaw.isEmpty ||
              requisitoRaw.toLowerCase() == 'ninguno' ||
              requisitoRaw.toLowerCase() == 'ninguna') {
            return false;
          }

          final requisitos =
              requisitoRaw
                  .replaceAll(RegExp(r'[,/;]'), ' ')
                  .split(' ')
                  .where((r) => r.isNotEmpty)
                  .toList();

          return requisitos.contains(materiaBase['codigo']);
        }).toList();

    // Mover cada dependiente al siguiente futuro
    for (var dep in dependientes) {
      futuros[futuroIndex].removeWhere((m) => m['codigo'] == dep['codigo']);

      if (futuroIndex + 1 >= futuros.length) {
        futuros.add([]);
      }

      futuros[futuroIndex + 1].add(dep);

      // Recursivamente empujar dependientes en cadena
      _empujarDependientes(futuroIndex + 1, dep);
    }
  }

  void _moverMateria(Map<String, dynamic> materia) {
    setState(() {
      for (var i = 0; i < futuros.length; i++) {
        if (futuros[i].any((m) => m['codigo'] == materia['codigo'])) {
          // Eliminar la materia de su futuro actual
          futuros[i].removeWhere((m) => m['codigo'] == materia['codigo']);

          // Asegurar que exista el siguiente futuro
          if (i + 1 >= futuros.length) {
            futuros.add([]);
          }

          // Pasar la materia al futuro siguiente
          futuros[i + 1].add(materia);

          // Reubicar dependientes que estaban en el mismo futuro
          _empujarDependientes(i + 1, materia);

          break;
        }
      }
    });

    _guardarFuturos();
  }
}
