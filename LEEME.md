# Faro de Bruma

El faro se apagó. Cruza el bosque, recoge las luciérnagas que encuentres y devuelve la luz a la costa.

## Cómo jugar

1. Si descargaste el ZIP, extráelo.
2. En el administrador de proyectos de Godot 4.5, elige **Importar** y abre `project.godot`.
3. Pulsa **F5** para ejecutar el proyecto y **Comenzar** para jugar.

| Acción | Teclas |
| --- | --- |
| Moverse | A / D o ← / → |
| Saltar | Espacio, W o ↑ |
| Pausar o continuar | Esc |
| Reiniciar el recorrido | R |

Mantén pulsado el salto para llegar más lejos. Si caes sobre una sombra, la disipas y rebotas. La linterna que se enciende a mitad del recorrido marca el punto donde reapareces. Recoger las 25 luciérnagas es opcional.

## Editar el proyecto

La escena principal es `scenes/faro.tscn`. Las plataformas, los peligros, las luciérnagas y el punto de control se editan en `scripts/level_data.gd`. Los gráficos y sonidos se generan en el juego. El proyecto funciona sin complementos ni archivos de recursos externos.
