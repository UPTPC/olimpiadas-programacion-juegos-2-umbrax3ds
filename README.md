# Pharus In Nebula

**Un juego de plataformas 2D sobre una última luz en medio de la bruma.**

La marea de bruma ha apagado el faro. Nora lleva la última chispa desde el bosque hasta la costa para encenderlo de nuevo y ayudar a quienes buscan el camino a casa. Durante el viaje deberá cruzar seis escenarios, superar enemigos y enfrentarse al Guardián de la Bruma.

Proyecto del equipo **UmbraX3ds** para las Olimpiadas de Programación de Juegos 2027 de la UPTPC.

## Cómo jugar

1. Instala [Godot Engine](https://godotengine.org/download/) y abre el administrador de proyectos. El proyecto está configurado para **Godot 4.5** y el renderizador GL Compatibility. La guía del proyecto indica Godot 4.5.1 o 4.7.
2. Clona el repositorio o descarga y extrae su ZIP desde GitHub.
3. En Godot, pulsa **Importar** y selecciona el archivo `project.godot`.
4. Abre el proyecto y pulsa **F5**. En el menú selecciona **Jugar** y comienza por **El sendero**.

Los siguientes niveles se desbloquean al superar el anterior. El progreso se guarda localmente.

| Acción | Teclas |
| --- | --- |
| Moverse | A / D o flechas izquierda / derecha |
| Saltar | Espacio, W o flecha arriba |
| Impulso | Mayús o X; usa WASD o las flechas para elegir la dirección |
| Deslizarse por una pared | Mantén la dirección hacia la pared mientras caes |
| Saltar de una pared | Pulsa salto mientras tocas una pared en el aire |
| Pausar | Esc |
| Reiniciar la etapa | R |
| Elegir en el mapa | Flechas izquierda / derecha y Enter, o clic |

Mantén pulsado el salto para ganar altura. El impulso se recarga al aterrizar o tocar una baliza turquesa. Nora comienza con tres destellos de luz: cada impacto apaga uno y cada cinco luciérnagas recogidas recupera uno. Los puntos de control restauran la luz y sirven como lugar de regreso si caes o la agotas.

## El viaje

1. **El sendero**
2. **Las ruinas**
3. **La garganta**
4. **Las grúas**
5. **El arrecife**
6. **El faro**, donde espera el jefe final.

El juego incluye un mapa de selección, plataformas móviles, puntos de control, enemigos, música y efectos sonoros generados dentro del proyecto.

## Editar el proyecto

El juego está desarrollado con **Godot Engine 4** y **GDScript**. Las escenas de los niveles se pueden abrir y editar en la vista 2D de Godot.

| Contenido | Archivos principales |
| --- | --- |
| Niveles | [`scenes/niveles/`](scenes/niveles/) |
| Movimiento y habilidades de Nora | [`scripts/player.gd`](scripts/player.gd) |
| Enemigos y jefe | [`scripts/enemy.gd`](scripts/enemy.gd), [`scripts/acechador.gd`](scripts/acechador.gd), [`scripts/boss.gd`](scripts/boss.gd) |
| Partida y lectura de niveles | [`scripts/partida.gd`](scripts/partida.gd), [`scripts/nivel_editable.gd`](scripts/nivel_editable.gd) |
| Portada, mapa y progreso | [`scripts/portada.gd`](scripts/portada.gd), [`scripts/viaje.gd`](scripts/viaje.gd), [`scripts/viaje_app.gd`](scripts/viaje_app.gd) |
| Historia | [`scripts/relato.gd`](scripts/relato.gd), [`scenes/historia.tscn`](scenes/historia.tscn) |
| Música y efectos | [`scripts/musica.gd`](scripts/musica.gd), [`scripts/sound.gd`](scripts/sound.gd) |

La [guía de edición y juego](LEEME.md) explica cómo modificar los niveles, la narración y las mecánicas.

## Equipo y entrega

- **Equipo:** UmbraX3ds.
- **Integrante registrado:** Eliel Serven ([@Tech-Flow-404](https://github.com/Tech-Flow-404)), capitán y líder técnico.
- **Repositorio oficial:** [UPTPC/olimpiadas-programacion-juegos-2-umbrax3ds](https://github.com/UPTPC/olimpiadas-programacion-juegos-2-umbrax3ds).
- **Rama de evaluación:** `main`. La rama `avance` se utiliza para integrar cambios antes de entregarlos.
- **Reglas de la competencia:** [consulta el texto conservado de la plantilla](docs/REGLAS-OLIMPIADA.md).

## Licencia

El proyecto se publica bajo la **GNU General Public License v3.0**. Consulta el texto completo en [`LICENSE`](LICENSE).
