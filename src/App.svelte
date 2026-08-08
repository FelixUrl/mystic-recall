<script lang="ts">
  import { onMount } from 'svelte';
  import { FFmpeg } from '@ffmpeg/ffmpeg';
  import { fetchFile, toBlobURL } from '@ffmpeg/util';

  let ffmpegLoaded = false;
  let videoFile: File | null = null;
  let videoSrc = '';
  let startTime = 0;
  let endTime = 10;
  let duration = 0;
  let isProcessing = false;
  let progress = 0;
  
  let enableCompression = false; 
  let compressionRate = 30; 

  let videoElement: HTMLVideoElement;
  const ffmpeg = new FFmpeg();

  async function loadFFmpeg() {
    const baseURL = 'https://unpkg.com/@ffmpeg/core@0.12.6/dist/esm';
    
    ffmpeg.on('log', ({ message }) => console.log(message));
    ffmpeg.on('progress', ({ progress: p }) => {
      progress = Math.round(p * 100);
    });

    await ffmpeg.load({
      coreURL: await toBlobURL(`${baseURL}/ffmpeg-core.js`, 'text/javascript'),
      wasmURL: await toBlobURL(`${baseURL}/ffmpeg-core.wasm`, 'application/wasm'),
    });
    
    ffmpegLoaded = true;
  }

  onMount(() => {
    loadFFmpeg();
  });

  function handleFileChange(e: Event) {
    const target = e.target as HTMLInputElement;
    const file = target.files?.[0];
    if (file) {
      videoFile = file;
      videoSrc = URL.createObjectURL(file);
    }
  }

  function handleMetadata() {
    if (videoElement) {
      duration = videoElement.duration;
      endTime = duration;
    }
  }

  function setStartFromPlayer() {
    if (videoElement) {
      startTime = Math.min(videoElement.currentTime, endTime - 0.1);
    }
  }

  function setEndFromPlayer() {
    if (videoElement) {
      endTime = Math.max(videoElement.currentTime, startTime + 0.1);
    }
  }

  async function handleTrim() {
    if (!videoFile) return;
    isProcessing = true;
    progress = 0;

    const inputName = 'input.mp4';
    const outputName = 'output.mp4';

    await ffmpeg.writeFile(inputName, await fetchFile(videoFile));

    let ffmpegArgs = [
      '-ss', startTime.toString(),
      '-to', endTime.toString(),
      '-i', inputName
    ];

    if (!enableCompression) {
      ffmpegArgs.push('-c', 'copy');
    } else {
      const crf = Math.round(18 + (compressionRate / 100) * (51 - 18));
      ffmpegArgs.push(
        '-c:v', 'libx264',
        '-crf', crf.toString(),
        '-preset', 'veryfast',
        '-c:a', 'aac'
      );
    }

    ffmpegArgs.push(outputName);

    await ffmpeg.exec(ffmpegArgs);

    const data = await ffmpeg.readFile(outputName);
    const blob = new Blob([data], { type: 'video/mp4' });
    
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `trimmed_${videoFile.name}`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);

    isProcessing = false;
  }

  function reset() {
    videoSrc = '';
    videoFile = null;
    startTime = 0;
    progress = 0;
    enableCompression = false;
    compressionRate = 30;
  }
</script>

<main class="app-container">
  <div class="card">
    
    <header class="header">
      <h1 class="title">Mystic Flow</h1>
      <p class="subtitle">
        {!ffmpegLoaded ? 'Loading video modules...' : 'Ready. Video is processed directly in your browser.'}
      </p>
    </header>

    {#if !videoSrc}
      <div class="dropzone">
        <input type="file" accept="video/*" on:change={handleFileChange} class="file-input" />
        <div class="dropzone-content">
          <div class="icon">🎬</div>
          <p class="main-text">Drag and drop your video here, or click to browse</p>
          <p class="sub-text">Files are not uploaded to the server. Processing is strictly local.</p>
        </div>
      </div>
    {:else}
      <div class="editor-space">
        <div class="video-wrapper">
          <video bind:this={videoElement} src={videoSrc} controls on:loadedmetadata={handleMetadata}>
            <track kind="captions" />
          </video>
        </div>

        <div class="player-shortcuts">
          <button on:click={setStartFromPlayer} class="btn-shortcut start-border">
            ⏱️ Set Current Time as Start
          </button>
          <button on:click={setEndFromPlayer} class="btn-shortcut end-border">
            ⏱️ Set Current Time as End
          </button>
        </div>

        <div class="controls-card">
          <div class="range-grid">
            <div class="range-group">
              <label>Start: <span class="time-badge start-color">{startTime.toFixed(1)}s</span></label>
              <input type="range" min="0" max={duration} step="0.1" bind:value={startTime} class="slider slider-start" />
            </div>
            <div class="range-group">
              <label>End: <span class="time-badge end-color">{endTime.toFixed(1)}s</span></label>
              <input type="range" min="0" max={duration} step="0.1" bind:value={endTime} class="slider slider-end" />
            </div>
          </div>
          <div class="duration-info">
            Selected duration: <strong>{(endTime - startTime).toFixed(1)} sec.</strong>
          </div>
        </div>

        <div class="controls-card compression-card" class:disabled-card={!enableCompression}>
          <div class="checkbox-container">
            <label class="checkbox-label">
              <input type="checkbox" bind:checked={enableCompression} class="checkbox-input" />
              <span class="checkbox-custom"></span>
              <span class="checkbox-text">Enable Video Compression</span>
            </label>
          </div>

          <div class="range-group slider-box">
            <div class="flex-row">
              <label for="compression" class="slider-title">Compression Rate:</label>
              <span class="compression-badge" class:active={enableCompression}>
                {!enableCompression ? 'Disabled' : `${compressionRate}% Squeezed`}
              </span>
            </div>
            <input 
              id="compression"
              type="range" 
              min="1" 
              max="100" 
              step="1" 
              bind:value={compressionRate} 
              disabled={!enableCompression}
              class="slider slider-compression" 
            />
            <span class="compression-hint">
              {!enableCompression 
                ? '⚡ Running in Instant Mode (-c copy). Trimming takes less than a second.' 
                : '🐢 Running in Render Mode. Process will take longer, but the file size will be significantly reduced.'}
            </span>
          </div>
        </div>

        <div class="actions">
          <button on:click={handleTrim} disabled={isProcessing || !ffmpegLoaded} class="btn-submit">
            {isProcessing ? `Processing... ${progress}%` : 'Trim & Download'}
          </button>
          <button on:click={reset} class="btn-reset" disabled={isProcessing}>Choose another video</button>
        </div>
      </div>
    {/if}
  </div>
</main>

<style>
  :global(body) {
    margin: 0;
    padding: 0;
    font-family: system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
    background-color: #090d16;
    color: #f1f5f9;
  }

  .app-container {
    min-height: 100vh;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 24px;
    box-sizing: border-box;
  }

  .card {
    width: 100%;
    max-width: 700px;
    background-color: #111827;
    border: 1px solid #1f2937;
    border-radius: 16px;
    padding: 32px;
    box-shadow: 0 25px 50px -12px rgba(0, 0, 0, 0.5);
  }

  .header {
    text-align: center;
    margin-bottom: 32px;
  }

  .title {
    margin: 0;
    font-size: 28px;
    font-weight: 800;
    letter-spacing: -0.5px;
    background: linear-gradient(90deg, #ff5e3a, #ff9233);
    -webkit-background-clip: text;
    -webkit-text-fill-color: transparent;
  }

  .subtitle {
    color: #9ca3af;
    font-size: 14px;
    margin-top: 8px;
    margin-bottom: 0;
  }

  .dropzone {
    border: 2px dashed #374151;
    border-radius: 12px;
    padding: 48px 24px;
    text-align: center;
    position: relative;
    transition: border-color 0.2s ease;
  }

  .dropzone:hover {
    border-color: #ff733b;
  }

  .file-input {
    position: absolute;
    inset: 0;
    opacity: 0;
    cursor: pointer;
  }

  .icon {
    font-size: 40px;
    margin-bottom: 12px;
  }

  .main-text {
    font-weight: 500;
    color: #e5e7eb;
    margin: 0 0 6px 0;
  }

  .sub-text {
    font-size: 12px;
    color: #6b7280;
    margin: 0;
  }

  .editor-space {
    display: flex;
    flex-direction: column;
    gap: 20px;
  }

  .video-wrapper {
    background-color: #000;
    border-radius: 12px;
    overflow: hidden;
    aspect-ratio: 16 / 9;
    display: flex;
    align-items: center;
    justify-content: center;
    border: 1px solid #1f2937;
  }

  video {
    max-width: 100%;
    max-height: 100%;
  }

  .player-shortcuts {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 16px;
  }

  .btn-shortcut {
    background-color: #1f2937;
    border: 1px solid transparent;
    color: #e5e7eb;
    padding: 12px;
    border-radius: 8px;
    cursor: pointer;
    font-size: 13px;
    font-weight: 500;
    transition: background-color 0.2s, border-color 0.2s;
  }

  .btn-shortcut:hover {
    background-color: #374151;
  }

  .start-border:hover { border-color: #ff5e3a; }
  .end-border:hover { border-color: #ff9233; }

  .controls-card {
    background-color: #030712;
    border: 1px solid #1f2937;
    border-radius: 12px;
    padding: 20px;
    transition: opacity 0.2s, border-color 0.2s;
  }

  .compression-card {
    border-color: #4b5563;
  }

  .disabled-card {
    border-color: #1f2937;
  }

  .disabled-card .slider-box {
    opacity: 0.4;
    pointer-events: none;
  }

  .checkbox-container {
    margin-bottom: 16px;
    padding-bottom: 14px;
    border-bottom: 1px solid #1f2937;
  }

  .checkbox-label {
    display: flex;
    align-items: center;
    cursor: pointer;
    user-select: none;
  }

  .checkbox-input {
    position: absolute;
    opacity: 0;
    cursor: pointer;
    height: 0;
    width: 0;
  }

  .checkbox-custom {
    position: relative;
    height: 20px;
    width: 20px;
    background-color: #1f2937;
    border: 1px solid #374151;
    border-radius: 6px;
    margin-right: 12px;
    transition: background-color 0.2s, border-color 0.2s;
  }

  .checkbox-label:hover .checkbox-input ~ .checkbox-custom {
    border-color: #eab308;
  }

  .checkbox-input:checked ~ .checkbox-custom {
    background-color: #eab308;
    border-color: #eab308;
  }

  .checkbox-custom:after {
    content: "";
    position: absolute;
    display: none;
    left: 6px;
    top: 2px;
    width: 5px;
    height: 10px;
    border: solid #030712;
    border-width: 0 2.5px 2.5px 0;
    transform: rotate(45deg);
  }

  .checkbox-input:checked ~ .checkbox-custom:after {
    display: block;
  }

  .checkbox-text {
    font-size: 14px;
    font-weight: 600;
    color: #e5e7eb;
  }

  .flex-row {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 4px;
  }

  .compression-badge {
    font-size: 12px;
    background-color: #1f2937;
    padding: 4px 8px;
    border-radius: 6px;
    color: #6b7280;
    font-weight: 600;
    transition: background-color 0.2s, color 0.2s;
  }

  .compression-badge.active {
    background-color: rgba(234, 179, 8, 0.1);
    color: #eab308;
    border: 1px solid rgba(234, 179, 8, 0.2);
  }

  .compression-hint {
    font-size: 11px;
    color: #6b7280;
    margin-top: 4px;
    line-height: 1.4;
    transition: color 0.2s;
  }

  .disabled-card .compression-hint {
    color: #4b5563;
  }

  .range-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 24px;
  }

  @media (max-width: 600px) {
    .range-grid {
      grid-template-columns: 1fr;
    }
    .player-shortcuts {
      grid-template-columns: 1fr;
      gap: 10px;
    }
  }

  .range-group {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  label {
    font-size: 14px;
    color: #9ca3af;
  }

  .time-badge {
    font-family: monospace;
    font-weight: bold;
    font-size: 14px;
  }

  .start-color { color: #ff5e3a; }
  .end-color { color: #ff9233; }

  .slider {
    width: 100%;
    height: 6px;
    border-radius: 4px;
    background: #1f2937;
    outline: none;
    -webkit-appearance: none;
    cursor: pointer;
  }

  .slider::-webkit-slider-thumb {
    -webkit-appearance: none;
    width: 16px;
    height: 16px;
    border-radius: 50%;
    transition: transform 0.1s;
  }

  .slider:active::-webkit-slider-thumb {
    transform: scale(1.2);
  }

  .slider-start::-webkit-slider-thumb { background: #ff5e3a; }
  .slider-end::-webkit-slider-thumb { background: #ff9233; }
  .slider-compression::-webkit-slider-thumb { background: #eab308; }
  .slider:disabled::-webkit-slider-thumb { background: #4b5563; cursor: not-allowed; }

  .duration-info {
    text-align: center;
    font-size: 13px;
    color: #6b7280;
    margin-top: 16px;
  }

  .duration-info strong {
    color: #e5e7eb;
  }

  .actions {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 16px;
  }

  .btn-submit {
    width: 100%;
    padding: 16px;
    border: none;
    border-radius: 12px;
    font-size: 16px;
    font-weight: 600;
    color: #fff;
    background: linear-gradient(90deg, #ff5e3a, #ff9233);
    cursor: pointer;
    transition: opacity 0.2s, transform 0.1s;
    box-shadow: 0 10px 20px -5px rgba(255, 94, 58, 0.3);
  }

  .btn-submit:hover:not(:disabled) {
    opacity: 0.95;
  }

  .btn-submit:active:not(:disabled) {
    transform: scale(0.99);
  }

  .btn-submit:disabled {
    background: #374151;
    color: #9ca3af;
    cursor: not-allowed;
    box-shadow: none;
  }

  .btn-reset {
    background: none;
    border: none;
    color: #6b7280;
    font-size: 13px;
    cursor: pointer;
    transition: color 0.2s;
  }

  .btn-reset:hover:not(:disabled) {
    color: #d1d5db;
  }
</style>
