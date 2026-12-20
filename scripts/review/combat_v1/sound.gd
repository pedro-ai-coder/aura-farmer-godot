extends RefCounted
## Original layered mono PCM. One mixer voice per gesture, including echoes.
## Layers: onset (ms), length (ms), start Hz, end Hz, grit, gain.
const SOUNDS := {
    "entry_sigma":[[0,350,164,45,0.06,0.58],[65,220,330,165,0.01,0.25]],
    "acquire":[[80,70,950,1380,0.01,0.30],[166,95,1480,1480,0.02,0.21]],
    "confirm_1":[[0,130,495,660,0.09,0.6],[38,90,990,1320,0.04,0.26]],
    "confirm_2":[[0,150,660,990,0.06,0.6],[37,135,1320,1980,0.04,0.26]],
    "verdict":[[0,96,2120,105,0.37,0.56],[23,420,188,42,0.13,0.74],[93,340,990,493,0.04,0.23],[136,124,1660,100,0.6,0.31]],
    "entry_cool-kid":[[0,120,230,460,0.2,0.4],[62,123,460,920,0.08,0.37],[125,220,920,1840,0.02,0.28]],
    "enter":[[0,57,2550,300,0.69,0.52],[17,340,255,54,0.19,0.7],[70,240,740,740,0.05,0.28],[128,253,1109,1109,0.04,0.27]],
    "entry_alpha":[[0,420,95,45,0.04,0.60],[72,254,296,440,0.04,0.26]],
    "brace":[[0,79,1070,644,0.32,0.45],[12,210,436,314,0.02,0.3]],
    "shock":[[0,465,170,39,0.08,0.73],[10,230,1330,96,0.66,0.38],[92,350,212,80,0.15,0.32],[190,370,396,198,0.03,0.29]],
    "heal":[[0,140,659,659,0.04,0.32],[65,210,990,990,0.02,0.32]],
    "viral":[[0,170,520,1040,0.1,0.32],[82,180,780,1560,0.1,0.3]]
}
const WEAPONS := {"no-cap":[610,105,0.5],"ratio-blaster":[1110,222,0.08],"brainrot-feed":[391,98,0.4],
    "keyboard-warrior":[1864,513,0.65],"touch-grass":[770,159,0.89],"ban-hammer":[181,47,0.35],
    "cope-shield":[823,440,0.16],"personal-space":[146,349,0.07],"chad-hands":[260,55,0.54]}

static func install(audio) -> void:
    if audio == null or not audio.playback_enabled or audio.clips.has("verdict"): return
    var bank := SOUNDS.duplicate()
    for i in 6:
        var note: int = [330,392,494,587,740,988][i]
        bank["tap_"+str(i)] = [[0,46,2010,260,0.7,0.6],[11,142,note,note,0.03+i*0.035,0.47],[58,35,1600,401,0.42,0.27]]
    for i in 3:
        bank["slam_"+str(i)] = [[0,280+i*30,174-i*13,57,0.22,0.64],[16,125,780,122,0.77,0.47],[74,220,165+55*i,112,0.04,0.28]]
        var hz := 440+i*110
        bank["ready_"+["sigma","cool-kid","alpha"][i]] = [[0,128,hz,hz,0.02,0.38],[86,233,hz*1.5,hz*1.5,0.02,0.37]]
    for id in WEAPONS:
        var w: Array = WEAPONS[id]
        bank["fire_"+id] = [[0,123,w[0],w[1],w[2],0.47],[26,94,w[0]*1.5,w[1],0.14,0.18]]
        bank["hit_"+id] = [[0,58,w[0]*1.8,w[1],0.52,0.48],[9,138,w[1],65,0.12,0.36]]
    for id in bank: audio.clips[id] = render(bank[id])

static func render(layers: Array) -> AudioStreamWAV:
    const RATE := 22050
    var samples := PackedFloat32Array()
    for layer in layers:
        var start := int(layer[0]*RATE/1000)
        var count := int(layer[1]*RATE/1000)
        samples.resize(maxi(samples.size(),start+count))
        var phase := 0.0
        for i in count:
            var t := float(i)/count
            phase += TAU*lerpf(layer[2],layer[3],t)/RATE
            var noise := fmod(sin(i*12.9898+7.82)*43758.5453,1.0)
            var env := minf(1.0,i/35.0)*(1.0-t)*(1.0-t)
            samples[start+i] += env*layer[5]*lerpf(sin(phase),noise,layer[4])
    var bytes := PackedByteArray()
    bytes.resize(2*samples.size())
    for i in samples.size(): bytes.encode_s16(2*i,roundi(tanh(samples[i])*29000))
    var clip := AudioStreamWAV.new()
    clip.format = AudioStreamWAV.FORMAT_16_BITS
    clip.mix_rate = RATE
    clip.data = bytes
    return clip
