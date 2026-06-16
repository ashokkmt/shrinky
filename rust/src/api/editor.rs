use image::DynamicImage;
use std::io::Cursor;

pub enum ImageCodec {
    MozJpeg,
    OxiPng,
    WebP,
    Avif,
}

#[derive(Clone, Debug)]
pub struct TargetSizeIteration {
    pub iteration_number: i32,
    pub quality_used: f32,
    pub encoded_size_kb: i32,
    pub iteration_time_ms: i64,
    pub distance_from_target_kb: i32,
    pub is_best_candidate_update: bool,
}

#[derive(Clone, Debug)]
pub struct TargetSizeMetrics {
    pub target_size_total_ms: i64,
    pub target_iterations: i32,
    pub iterations: Vec<TargetSizeIteration>,
    pub final_selected_size_kb: i32,
    pub final_selected_quality: f32,
}

#[derive(Clone, Debug)]
pub struct LoadMetrics {
    pub file_read_ms: i64,
    pub jpeg_decode_ms: i64,
    pub exif_parse_ms: i64,
    pub original_image_init_ms: i64,
    pub proxy_generation_ms: i64,
}

#[derive(Clone, Debug)]
pub struct ApplyMetrics {
    pub apply_edits_ms: i64,
    pub crop_ms: i64,
    pub rotate_ms: i64,
    pub flip_ms: i64,
    pub straighten_ms: i64,
    pub resize_ms: i64,
    pub clone_original_ms: i64,
    pub resize_filter_type: Option<String>,
    pub resize_source_dimensions: Option<String>,
    pub resize_target_dimensions: Option<String>,
}

pub struct ProcessedImage {
    pub bytes: Vec<u8>,
    pub width: u32,
    pub height: u32,
    pub size_bytes: u64,
    pub encode_time_ms: i64,
    pub target_size_metrics: Option<TargetSizeMetrics>,
    pub codec_used: Option<String>,
    pub quality_used: Option<f32>,
}

pub enum EditOperation {
    Crop { x: u32, y: u32, width: u32, height: u32 },
    Resize { width: u32, height: u32 },
    Rotate { degrees: i32 },
    Straighten { degrees: f64 },
    Flip { horizontal: bool, vertical: bool },
}

#[flutter_rust_bridge::frb(opaque)]
pub struct EditorEngine {
    original_image: DynamicImage,
    proxy_image: DynamicImage,
    proxy_scale_factor: f32,
    image: DynamicImage,
    pub load_metrics: Option<LoadMetrics>,
}

impl EditorEngine {
    pub fn load_from_path(path: String) -> anyhow::Result<Self> {
        let mut metrics = LoadMetrics { file_read_ms: 0, jpeg_decode_ms: 0, exif_parse_ms: 0, original_image_init_ms: 0, proxy_generation_ms: 0 };
        
        let start = std::time::Instant::now();
        let bytes = std::fs::read(&path)?;
        metrics.file_read_ms = start.elapsed().as_millis() as i64;

        let start = std::time::Instant::now();
        let mut image = image::load_from_memory(&bytes)?;
        metrics.jpeg_decode_ms = start.elapsed().as_millis() as i64;
        
        let start = std::time::Instant::now();
        if let Ok(exif_data) = exif::Reader::new().read_from_container(&mut std::io::Cursor::new(&bytes)) {
            if let Some(orientation) = exif_data.get_field(exif::Tag::Orientation, exif::In::PRIMARY) {
                if let exif::Value::Short(ref v) = orientation.value {
                    if let Some(&orientation_value) = v.first() {
                        image = match orientation_value {
                            2 => image.fliph(),
                            3 => image.rotate180(),
                            4 => image.flipv(),
                            5 => image.rotate90().fliph(),
                            6 => image.rotate90(),
                            7 => image.rotate270().fliph(),
                            8 => image.rotate270(),
                            _ => image,
                        };
                    }
                }
            }
        }
        metrics.exif_parse_ms = start.elapsed().as_millis() as i64;

        let start = std::time::Instant::now();
        let original_image = image.clone();
        metrics.original_image_init_ms = start.elapsed().as_millis() as i64;
        
        let start = std::time::Instant::now();
        let max_dim = 1440.0;
        let w = original_image.width() as f32;
        let h = original_image.height() as f32;
        let mut proxy_scale_factor = 1.0;
        let mut proxy_image = original_image.clone();
        
        if w > max_dim || h > max_dim {
            let scale = if w > h { max_dim / w } else { max_dim / h };
            let proxy_w = (w * scale).round() as u32;
            let proxy_h = (h * scale).round() as u32;
            proxy_image = original_image.resize_exact(proxy_w, proxy_h, image::imageops::FilterType::Triangle);
            proxy_scale_factor = w / (proxy_w as f32);
        }
        metrics.proxy_generation_ms = start.elapsed().as_millis() as i64;

        tracing::info!(
            file_read_ms = metrics.file_read_ms,
            jpeg_decode_ms = metrics.jpeg_decode_ms,
            exif_parse_ms = metrics.exif_parse_ms,
            original_image_init_ms = metrics.original_image_init_ms,
            proxy_generation_ms = metrics.proxy_generation_ms,
            "Loaded image from path"
        );

        Ok(Self { original_image, proxy_image, proxy_scale_factor, image, load_metrics: Some(metrics) })
    }

    pub fn get_load_metrics(&self) -> Option<LoadMetrics> {
        self.load_metrics.clone()
    }

    pub fn get_proxy_scale_factor(&self) -> f32 {
        self.proxy_scale_factor
    }

    pub fn apply_operations(&mut self, operations: Vec<EditOperation>, is_export: bool) -> anyhow::Result<ApplyMetrics> {
        let mut metrics = ApplyMetrics { apply_edits_ms: 0, crop_ms: 0, resize_ms: 0, rotate_ms: 0, flip_ms: 0, straighten_ms: 0, clone_original_ms: 0, resize_filter_type: None, resize_source_dimensions: None, resize_target_dimensions: None };
        let apply_start = std::time::Instant::now();
        let clone_start = std::time::Instant::now();
        
        if is_export {
            self.image = self.original_image.clone();
        } else {
            self.image = self.proxy_image.clone();
        }
        metrics.clone_original_ms = clone_start.elapsed().as_millis() as i64;
        
        let scale = if is_export { 1.0 } else { 1.0 / self.proxy_scale_factor };
        
        for op in operations {
            match op {
                EditOperation::Crop { x, y, width, height } => {
                    let start = std::time::Instant::now();
                    let sx = (x as f32 * scale).round() as u32;
                    let sy = (y as f32 * scale).round() as u32;
                    let sw = (width as f32 * scale).round() as u32;
                    let sh = (height as f32 * scale).round() as u32;
                    self.image = self.image.crop(sx, sy, sw, sh);
                    metrics.crop_ms += start.elapsed().as_millis() as i64;
                }
                EditOperation::Resize { width, height } => {
                    let start = std::time::Instant::now();
                    let sw = (width as f32 * scale).round() as u32;
                    let sh = (height as f32 * scale).round() as u32;
                    metrics.resize_source_dimensions = Some(format!("{}x{}", self.image.width(), self.image.height()));
                    metrics.resize_target_dimensions = Some(format!("{}x{}", sw, sh));
                    let filter = if !is_export {
                        metrics.resize_filter_type = Some("Triangle".to_string());
                        image::imageops::FilterType::Triangle // Fast Bilinear for UI
                    } else {
                        metrics.resize_filter_type = Some("Lanczos3".to_string());
                        image::imageops::FilterType::Lanczos3 // High-quality for Export
                    };
                    self.image = self.image.resize_exact(sw, sh, filter);
                    metrics.resize_ms += start.elapsed().as_millis() as i64;
                }
                EditOperation::Rotate { degrees } => {
                    let start = std::time::Instant::now();
                    self.image = match degrees % 360 {
                        90 | -270 => self.image.rotate90(),
                        180 | -180 => self.image.rotate180(),
                        270 | -90 => self.image.rotate270(),
                        _ => self.image.clone(),
                    };
                    metrics.rotate_ms += start.elapsed().as_millis() as i64;
                }
                EditOperation::Flip { horizontal, vertical } => {
                    let start = std::time::Instant::now();
                    if horizontal {
                        self.image = self.image.fliph();
                    }
                    if vertical {
                        self.image = self.image.flipv();
                    }
                    metrics.flip_ms += start.elapsed().as_millis() as i64;
                }
                EditOperation::Straighten { degrees } => {
                    let start = std::time::Instant::now();
                    if degrees != 0.0 {
                        let rad = degrees.to_radians() as f32;
                        let rgba = self.image.to_rgba8();
                        let fill = image::Rgba([0, 0, 0, 0]);
                        let rotated = imageproc::geometric_transformations::rotate_about_center(
                            &rgba,
                            rad,
                            imageproc::geometric_transformations::Interpolation::Bilinear,
                            fill,
                        );
                        
                        let w = self.image.width() as f32;
                        let h = self.image.height() as f32;
                        let theta = rad.abs();
                        let cos_t = theta.cos();
                        let sin_t = theta.sin();
                        
                        let scale = 1.0 / (cos_t + sin_t * (w / h).max(h / w));
                        let crop_w = (w * scale).round() as u32;
                        let crop_h = (h * scale).round() as u32;
                        let crop_x = (self.image.width() - crop_w) / 2;
                        let crop_y = (self.image.height() - crop_h) / 2;
                        
                        let cropped = image::imageops::crop_imm(&rotated, crop_x, crop_y, crop_w, crop_h).to_image();
                        self.image = image::DynamicImage::ImageRgba8(cropped);
                    }
                    metrics.straighten_ms += start.elapsed().as_millis() as i64;
                }
            }
        }
        metrics.apply_edits_ms = apply_start.elapsed().as_millis() as i64;
        
        tracing::info!(
            apply_edits_ms = metrics.apply_edits_ms,
            crop_ms = metrics.crop_ms,
            resize_ms = metrics.resize_ms,
            rotate_ms = metrics.rotate_ms,
            flip_ms = metrics.flip_ms,
            straighten_ms = metrics.straighten_ms,
            is_export = is_export,
            "Applied edits to image"
        );
        
        Ok(metrics)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn get_width(&self) -> u32 {
        self.image.width()
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn get_height(&self) -> u32 {
        self.image.height()
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn calculate_dimensions(original_width: u32, original_height: u32, operations: Vec<EditOperation>) -> (u32, u32) {
        let mut w = original_width;
        let mut h = original_height;
        
        for op in operations {
            match op {
                EditOperation::Crop { width, height, .. } => {
                    w = width;
                    h = height;
                }
                EditOperation::Resize { width, height } => {
                    w = width;
                    h = height;
                }
                EditOperation::Rotate { degrees } => {
                    match degrees % 360 {
                        90 | -270 | 270 | -90 => {
                            let temp = w;
                            w = h;
                            h = temp;
                        }
                        _ => {}
                    }
                }
                EditOperation::Straighten { degrees } => {
                    if degrees != 0.0 {
                        let w_f = w as f32;
                        let h_f = h as f32;
                        let rad = degrees.abs().to_radians() as f32;
                        let cos_t = rad.cos();
                        let sin_t = rad.sin();
                        let scale = 1.0 / (cos_t + sin_t * (w_f / h_f).max(h_f / w_f));
                        w = (w_f * scale).round() as u32;
                        h = (h_f * scale).round() as u32;
                    }
                }
                EditOperation::Flip { .. } => {} // Flip does not change dimensions
            }
        }
        
        (w, h)
    }

    pub fn encode_mozjpeg(&self, quality: f32) -> anyhow::Result<ProcessedImage> {
        let start = std::time::Instant::now();
        let rgb = self.image.to_rgb8();
        let width = rgb.width() as usize;
        let height = rgb.height() as usize;
        let pixels = rgb.into_raw();
        
        let mut comp = mozjpeg::Compress::new(mozjpeg::ColorSpace::JCS_RGB);
        comp.set_size(width, height);
        comp.set_quality(quality);
        
        let mut comp = comp.start_compress(Vec::new())?;
        comp.write_scanlines(&pixels)?;
        let dest = comp.finish()?;
        
        let size_bytes = dest.len() as u64;
        Ok(ProcessedImage {
            bytes: dest,
            width: width as u32,
            height: height as u32,
            size_bytes,
            encode_time_ms: start.elapsed().as_millis() as i64,
            target_size_metrics: None,
            codec_used: Some("MozJPEG".to_string()),
            quality_used: Some(quality),
        })
    }

    pub fn encode_oxipng(&self) -> anyhow::Result<ProcessedImage> {
        let start = std::time::Instant::now();
        let options = oxipng::Options::from_preset(4);

        let mut basic_png = Vec::new();
        let mut cursor = Cursor::new(&mut basic_png);
        self.image.write_to(&mut cursor, image::ImageFormat::Png)?;
        
        let optimized = oxipng::optimize_from_memory(&basic_png, &options)?;
        
        let size_bytes = optimized.len() as u64;
        Ok(ProcessedImage {
            bytes: optimized,
            width: self.image.width(),
            height: self.image.height(),
            size_bytes,
            encode_time_ms: start.elapsed().as_millis() as i64,
            target_size_metrics: None,
            codec_used: Some("OxiPNG".to_string()),
            quality_used: None,
        })
    }

    pub fn encode_webp(&self, quality: f32) -> anyhow::Result<ProcessedImage> {
        let start = std::time::Instant::now();
        let encoder = webp::Encoder::from_image(&self.image).map_err(|e| anyhow::anyhow!("WebP encoding failed: {:?}", e))?;
        let memory = encoder.encode(quality);
        
        let dest = memory.to_vec();
        let size_bytes = dest.len() as u64;
        Ok(ProcessedImage {
            bytes: dest,
            width: self.image.width(),
            height: self.image.height(),
            size_bytes,
            encode_time_ms: start.elapsed().as_millis() as i64,
            target_size_metrics: None,
            codec_used: Some("WebP".to_string()),
            quality_used: Some(quality),
        })
    }

    pub fn encode_avif(&self, quality: f32) -> anyhow::Result<ProcessedImage> {
        let start = std::time::Instant::now();
        let rgba = self.image.to_rgba8();
        let width = rgba.width() as usize;
        let height = rgba.height() as usize;
        
        let ravif_pixels: Vec<ravif::RGBA8> = rgba.as_raw().chunks_exact(4).map(|chunk| {
            ravif::RGBA8::new(chunk[0], chunk[1], chunk[2], chunk[3])
        }).collect();
        
        let img = ravif::Img::new(ravif_pixels.as_slice(), width, height);
        
        let encoder = ravif::Encoder::new()
            .with_quality(quality)
            .with_speed(6);
            
        let dest = encoder.encode_rgba(img)?.avif_file;
        
        let size_bytes = dest.len() as u64;
        Ok(ProcessedImage {
            bytes: dest,
            width: width as u32,
            height: height as u32,
            size_bytes,
            encode_time_ms: start.elapsed().as_millis() as i64,
            target_size_metrics: None,
            codec_used: Some("AVIF".to_string()),
            quality_used: Some(quality),
        })
    }

    pub fn encode_target_size(&self, codec: ImageCodec, target_bytes: u64) -> anyhow::Result<ProcessedImage> {
        let overall_start = std::time::Instant::now();
        let mut low = 1.0;
        let mut high = 100.0;
        let mut best_result: Option<ProcessedImage> = None;
        let mut best_diff = u64::MAX;
        
        let mut iterations_metrics = Vec::new();

        // Use up to 8 iterations for high accuracy
        for i in 0..8 {
            let mid = (low + high) / 2.0;
            
            let result = match codec {
                ImageCodec::MozJpeg => self.encode_mozjpeg(mid),
                ImageCodec::WebP => self.encode_webp(mid),
                ImageCodec::Avif => self.encode_avif(mid),
                ImageCodec::OxiPng => return self.encode_oxipng(), // PNG size is mostly fixed
            }?;
            
            let is_under = result.size_bytes <= target_bytes;
            let diff = (result.size_bytes as i64 - target_bytes as i64).abs() as u64;
            
            let mut is_better = false;
            if let Some(best) = &best_result {
                let best_was_under = best.size_bytes <= target_bytes;
                if is_under && !best_was_under {
                    is_better = true; // We found an under-target size, beats any over-target
                } else if !is_under && best_was_under {
                    is_better = false; // Over-target never beats under-target
                } else {
                    is_better = diff < best_diff; // Compare diffs if both are under or both are over
                }
            } else {
                is_better = true;
            }

            iterations_metrics.push(TargetSizeIteration {
                iteration_number: i + 1,
                quality_used: mid,
                encoded_size_kb: (result.size_bytes / 1024) as i32,
                iteration_time_ms: result.encode_time_ms,
                distance_from_target_kb: (diff / 1024) as i32,
                is_best_candidate_update: is_better,
            });

            if is_better {
                best_diff = diff;
                
                let cloned_bytes = result.bytes.clone();
                best_result = Some(ProcessedImage {
                    bytes: cloned_bytes,
                    width: result.width,
                    height: result.height,
                    size_bytes: result.size_bytes,
                    encode_time_ms: 0, // Will be replaced below
                    target_size_metrics: None,
                    codec_used: result.codec_used.clone(),
                    quality_used: result.quality_used,
                });
            }

            // Early exit if within 5% tolerance AND it doesn't exceed target size
            let tolerance = (target_bytes as f64 * 0.05) as u64;
            if diff <= tolerance && is_under {
                break;
            }

            if result.size_bytes > target_bytes {
                high = mid; // Too big, decrease quality
            } else {
                low = mid; // Too small, increase quality
            }
        }

        let mut final_res = best_result.ok_or_else(|| anyhow::anyhow!("Failed to target size"))?;
        final_res.encode_time_ms = overall_start.elapsed().as_millis() as i64;
        final_res.target_size_metrics = Some(TargetSizeMetrics {
            target_size_total_ms: final_res.encode_time_ms,
            target_iterations: iterations_metrics.len() as i32,
            iterations: iterations_metrics,
            final_selected_size_kb: (final_res.size_bytes / 1024) as i32,
            final_selected_quality: final_res.quality_used.unwrap_or(0.0),
        });
        
        tracing::info!(
            target_bytes = target_bytes,
            final_size_bytes = final_res.size_bytes,
            iterations = final_res.target_size_metrics.as_ref().unwrap().target_iterations,
            total_time_ms = final_res.encode_time_ms,
            "Target size encoding completed"
        );
        
        Ok(final_res)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{RgbImage, Rgb};
    use std::time::Instant;
    use std::path::Path;

    #[test]
    fn profile_pipeline() {
        let width = 4000;
        let height = 3000;
        println!("Generating synthetic {}x{} JPEG...", width, height);
        let mut img = RgbImage::new(width, height);
        for x in 0..width {
            for y in 0..height {
                let r = (x % 255) as u8;
                let g = (y % 255) as u8;
                let b = ((x + y) % 255) as u8;
                img.put_pixel(x, y, Rgb([r, g, b]));
            }
        }
        let temp_path = "test_12mp.jpg";
        img.save(temp_path).unwrap();

        println!("--- PROFILING PIPELINE ---");
        let start_decode = Instant::now();
        let mut engine = EditorEngine::load_from_path(temp_path.to_string()).unwrap();
        let decode_time = start_decode.elapsed().as_millis();
        println!("1. Decode time: {} ms", decode_time);

        let start_resize = Instant::now();
        engine.apply_operations(vec![EditOperation::Resize { width: 2000, height: 1500 }], false).unwrap();
        let resize_time = start_resize.elapsed().as_millis();
        println!("2. Resize time (4000x3000 -> 2000x1500 using Lanczos3): {} ms", resize_time);

        let start_preview = Instant::now();
        engine.apply_operations(vec![EditOperation::Resize { width: 1200, height: 900 }], true).unwrap();
        let preview_time = start_preview.elapsed().as_millis();
        println!("3. Preview generation time (4000x3000 -> 1200x900 using Lanczos3): {} ms", preview_time);

        let start_encode = Instant::now();
        let _ = engine.encode_mozjpeg(75.0).unwrap();
        let encode_time = start_encode.elapsed().as_millis();
        println!("4. Compression time (MozJPEG 75% on 1200x900): {} ms", encode_time);

        let start_target = Instant::now();
        let _ = engine.encode_target_size(ImageCodec::MozJpeg, 500 * 1024).unwrap();
        let target_time = start_target.elapsed().as_millis();
        println!("5. Target-size iteration time (7 iterations on 1200x900): {} ms", target_time);

        std::fs::remove_file(temp_path).unwrap();
    }
}
