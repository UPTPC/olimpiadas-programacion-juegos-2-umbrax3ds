# Faro de Bruma

Plataformas 2D con tres niveles, un mapa de selección y un jefe final. El proyecto contiene las escenas, los scripts y la configuración. Los gráficos y el sonido se generan en Godot y no requieren complementos ni descargas adicionales.

## Abrir y jugar

1. Extrae el ZIP completo en una carpeta.
2. En el administrador de proyectos de Godot 4.5.1 o 4.7, pulsa **Importar** y selecciona `project.godot`.
3. Pulsa **F5**, elige **Jugar** y entra al primer nivel desde el mapa. Cada nivel superado desbloquea el siguiente.

| Acción | Controles |
| --- | --- |
| Moverse | A / D o ← / → |
| Saltar | Espacio, W o ↑ |
| Pausar o continuar | Esc |
| Reiniciar el nivel | R |
| Elegir en el mapa | ← / → y Enter, o clic |

Mantén pulsado el salto para llegar más lejos. Esquiva las embestidas del Guardián y salta sobre él cuando brille en azul.

## Editar desde Godot

| Quiero cambiar | Abre |
| --- | --- |
| El sendero | `scenes/niveles/01-sendero.tscn` |
| Las ruinas | `scenes/niveles/02-ruinas.tscn` |
| El faro y la ubicación del jefe | `scenes/niveles/03-faro.tscn` |
| Menú y mapa | `scenes/viaje.tscn` |
| Movimiento de la exploradora | `scenes/personajes/exploradora.tscn` y `scripts/player.gd` |
| Enemigo común | `scenes/personajes/sombra.tscn` y `scripts/enemy.gd` |
| Ataques y aspecto del Guardián | `scenes/jefe.tscn` y `scripts/boss.gd` |
| Reglas del nivel, recogida y reaparición | `scenes/partida.tscn` y `scripts/partida.gd` |
| Desbloqueos y guardado | `scripts/viaje_app.gd` |

Abre un nivel en la vista **2D**. Mueve o redimensiona los rectángulos de `Terreno` y `Peligros`. Los grupos `Luciernagas` y `Enemigos` contienen marcadores que puedes arrastrar o duplicar. El metadato `patrulla` de cada sombra controla la distancia que puede recorrer a cada lado. Los marcadores `Inicio`, `PuntoDeControl`, `Meta` y `Jefe` indican posiciones dentro de la escena.

Pulsa **F6** con un nivel abierto para probar ese nivel sin pasar por el mapa. Pulsa **F5** para probar el recorrido completo con los desbloqueos.
