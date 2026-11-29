# Pipeline de renderização (validado no spike com FFmpeg 9.1)

Resultado do spike de 29/11/2026 com o projeto de demonstração
(3 imagens: 10 s + 15 s com fade de 1 s + 10 s com slide de 2 s = 32 s;
overlay de 10 s a 20 s; música de 20 s em loop; limite de 13 s/9 s/10 s).

## 1. Vídeo mestre

```
ffmpeg -loop 1 -framerate 30 -t <dur_i> -i <imagem_i> ...      # uma entrada por imagem
       -loop 1 -framerate 30 -t <total> -i <overlay_j> ...     # uma entrada por overlay
       -i <musica>
       -/filter_complex graph.txt                              # FFmpeg 9: "-/opção arquivo"
       -map [vout] -map [aout]
       -c:v libx264 -preset veryfast -crf 18 -pix_fmt yuv420p -color_range tv -r 30
       -force_key_frames <t1>,<t2>,... -forced-idr 1
       -c:a pcm_s16le -ar 48000 -t <total> master.mkv
```

Grafo (exemplo):

```
[0:v]scale=…,crop|pad=…,setsar=1,fps=30,format=yuv420p,settb=AVTB[v0];
[v0][v1]xfade=transition=fade:duration=1:offset=9[x1];        # offset = início do clipe (timeline)
[x1][v2]xfade=transition=slideleft:duration=2:offset=22[x2];
[x2][ov0]overlay=x=…:y=…:enable='between(t,10,20)':format=auto,
         scale=out_range=tv,format=yuv420p[vout];
[4:a]aloop=loop=-1:size=2e9,atrim=duration=32,afade=t=in:d=1,afade=t=out:st=30:d=2,volume=0.8[aout]
```

## 2. Divisão

```
ffmpeg -i master.mkv -map 0:v -c:v copy -f segment -segment_times t1,t2 \
       -reset_timestamps 1 -segment_format mp4 v%02d.mp4
```

Para cada parte `k` (de `a` a `b` segundos):

```
ffmpeg -i v0k.mp4 -i master.mkv -map 0:v -map 1:a -c:v copy \
       -af "atrim=start=a:end=b,asetpts=PTS-STARTPTS" -c:a aac -b:a 192k -ar 48000 \
       -movflags +faststart parte_k.mp4
```

## Armadilhas encontradas

| Problema | Causa | Solução |
|---|---|---|
| `Unrecognized option 'filter_complex_script'` | removido no FFmpeg 9 | `-/filter_complex arquivo` |
| saída `yuvj420p` | PNG de entrada é full range | `scale=out_range=tv` no fim do grafo + `-color_range tv` |
| parte 2 truncada (130 de 270 frames) | keyframe forçado não era IDR (GOP aberto) | `-forced-idr 1` |
| +2 frames por corte com `-ss/-t -c copy` | reordenação de B-frames | segment muxer nos keyframes forçados |
| `-frames:v N` com cópia truncava | comportamento do FFmpeg 9 com copy | não usar; segment muxer |
| áudio ~50 ms curto por parte | segment corta em pacotes AAC | áudio PCM no mestre + `atrim` exato por parte |

## Composição de imagens (decisão para a Fase 5)

O retângulo de cada imagem no canvas vem de `core/composition/composition.dart`
(o mesmo código usado pelo preview). No FFmpeg, todos os modos viram:

```
color=black:s=1080x1920:r=30[bg_i]; [i:v]scale=W:H[s_i]; [bg_i][s_i]overlay=x=X:y=Y:shortest=1
```

Assim, preview e render compartilham exatamente a mesma geometria.

## Transições: equivalência preview ↔ xfade (verificado na Fase 3)

Teste: vermelho → azul (e gradiente → azul), frame 6 de uma transição de
30 frames (progresso 20%).

| Projeto | xfade | Entrada da nova imagem | Imagem anterior |
|---|---|---|---|
| `slide-left` | `slideleft` | pela direita | empurrada para a esquerda |
| `slide-right` | `slideright` | pela esquerda | empurrada para a direita |
| `slide-up` | `slideup` | por baixo | empurrada para cima |
| `slide-down` | `slidedown` | por cima | empurrada para baixo |
| `fade` | `fade` | mistura linear | — |
| `dissolve` | `dissolve` | dissolve por ruído (preview aproxima com opacidade) | — |

O progresso do preview (`(frame − início) / frames da transição`) coincide com
o do xfade.

## Overlays no FFmpeg (Fase 5)

Retângulo vindo de `Composition.overlayRect` (centro x/y, largura × zoom):

```
[k:v]scale=W:H,format=rgba,colorchannelmixer=aa=<opacidade>[ov_k];
[base][ov_k]overlay=x=X:y=Y:enable='gte(t,<início>)*lt(t,<fim>)'[base']
```

Intervalo semiaberto `[início, fim)`, igual ao preview. Overlays são aplicados
depois das transições, na ordem da lista (o último fica por cima), e por
estarem no vídeo mestre mantêm os tempos globais em todas as partes.
