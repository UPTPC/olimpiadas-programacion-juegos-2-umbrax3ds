# Pharus In Nebula

La marea de bruma apagó el faro. Nora lleva la última chispa desde el bosque hasta la costa, donde el Guardián espera entre las sombras.

## Abrir y jugar

1. Clona el repositorio o extrae la carpeta completa del ZIP.
2. En Godot 4.5.1 o 4.7, pulsa **Importar** y selecciona `project.godot`.
3. Pulsa **F5**. Elige **Jugar** y selecciona **El sendero** en el mapa. Los siguientes cinco niveles se abren en orden al superar el anterior.

| Acción | Controles |
| --- | --- |
| Mover a Nora | A / D o ← / → |
| Saltar | Espacio, W o ↑ |
| Deslizarse por una pared | Mantén la dirección hacia la pared mientras caes |
| Saltar de pared | Pulsa Espacio mientras tocas la pared en el aire |
| Impulsarse | Mayús o X, con WASD o flechas para dirigir el impulso |
| Pausar o continuar | Esc |
| Reiniciar la etapa | R |
| Elegir en el mapa | ← / → y Enter, o clic / toque |
| Controles móviles (táctil) | Joystick izquierdo (mover y apuntar impulso), botones derechos (Saltar e Impulso) |

Mantén pulsado el salto para ganar altura. El impulso se recarga al aterrizar o al tocar una baliza turquesa. Nora empieza con tres destellos de luz. Cada impacto apaga uno y cada cinco luciérnagas recogidas recuperas uno. Un punto de control repone toda la luz. Si la luz se agota o Nora cae en un abismo, vuelve al último punto de control del nivel.

El impulso conserva la dirección que pulsaste, incluso si se ejecuta un instante después al recuperar la carga. En Las grúas, sigue las luciérnagas del pozo. Salta desde una pared, cambia de dirección en el aire y vuelve a pulsar salto al alcanzar la otra.

## Editar en Godot

| Qué quieres modificar | Dónde abrirlo |
| --- | --- |
| Los seis niveles | `scenes/niveles/01-sendero.tscn` a `06-faro.tscn` |
| Menú, mapa y navegación | `scenes/viaje.tscn`, `scripts/viaje.gd`, `scripts/portada.gd` |
| Diálogos y narración | `scenes/historia.tscn` y `scripts/relato.gd` |
| Velocidad, salto, impulso y luz de Nora | `scenes/personajes/exploradora.tscn` y `scripts/player.gd` |
| Sombras, voladores y vigías | `scripts/enemy.gd` y `scripts/acechador.gd` |
| El Guardián de la Bruma | `scenes/jefe.tscn` y `scripts/boss.gd` |
| Melodía y arreglos del menú, recorrido y jefe | `scripts/musica.gd` |
| Efectos sonoros | `scripts/sound.gd` |
| Reglas del nivel y desbloqueos | `scripts/partida.gd` y `scripts/viaje_app.gd` |

Abre una escena de nivel en la vista **2D**. Selecciona los rectángulos de `Terreno` y `Peligros` para moverlos o redimensionarlos. Arrastra los marcadores de `Luciernagas`, `Enemigos`, `Faroles`, `Carteles` o `PlataformasMoviles` para ajustar sus posiciones. En el Inspector puedes cambiar el texto de un cartel con su metadato `texto`, y la trayectoria de una grúa con `desplazamiento`, `ancho` y `tiempo`.

Pulsa **F6** con una escena de nivel abierta para probarla directamente. Usa **F5** para recorrer el juego desde la portada, con el prólogo y el mapa. La música, los gráficos y los efectos se generan en Godot con los archivos del proyecto.

## Cómo seguir el código

1. `viaje_app.gd` recibe la elección del mapa y carga el nivel.
2. `nivel_editable.gd` lee los nodos que ves en el editor. `partida.gd` usa esos datos para montar el terreno, las balizas, los enemigos y las plataformas.
3. `player.gd` resuelve el movimiento en cada paso de física. `partida.gd` comprueba después el daño, las recogidas y la meta. Las señales actualizan `interface.gd`.

Para cambiar el dibujo del terreno, abre `terrain.gd`. El suelo sólido usa los rectángulos de la escena. La decoración se divide en sectores para que el motor pueda descartar los que quedan fuera de cámara. La partitura de `musica.gd` se sigue editando como notas MIDI en el script. Godot prepara cada arreglo en segundo plano y lo reutiliza durante la sesión.
