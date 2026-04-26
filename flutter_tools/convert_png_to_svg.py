#!/usr/bin/env python3
"""
PNG 转 SVG 转换脚本（支持单色模式，可跟随主题变化）
需要安装: pip install pillow
可选安装: potrace (用于更好的矢量化效果)
"""

import sys
from PIL import Image
import subprocess
import os
import re

def convert_png_to_svg_simple(png_path, svg_path, monochrome=True):
    """
    将 PNG 转换为 SVG（简单方法，使用 PIL）
    monochrome: True = 单色模式（可跟随主题），False = 保留原色
    """
    try:
        # 1. 打开 PNG 图片
        img = Image.open(png_path)
        
        # 2. 获取图片尺寸
        width, height = img.size
        
        # 3. 转换为 RGBA（确保有透明通道）
        img = img.convert('RGBA')
        
        # 4. 创建 SVG 头部
        svg_content = f'''<?xml version="1.0" encoding="UTF-8"?>
<svg version="1.1" xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">
'''
        
        # 5. 遍历像素，生成矩形（简化版）
        # 注意：这种方法生成的 SVG 文件会比较大，适合小图标
        pixel_data = img.load()
        
        # 采样率（每隔 N 个像素取一个，减小文件大小）
        sample_rate = max(1, min(width, height) // 32)
        
        for y in range(0, height, sample_rate):
            for x in range(0, width, sample_rate):
                r, g, b, a = pixel_data[x, y]
                
                # 跳过完全透明的像素
                if a < 10:
                    continue
                
                # 单色模式：不指定 fill，让 Flutter 控制颜色
                if monochrome:
                    svg_content += f'  <rect x="{x}" y="{y}" width="{sample_rate}" height="{sample_rate}" opacity="{a/255:.2f}"/>\n'
                else:
                    # 保留原色
                    svg_content += f'  <rect x="{x}" y="{y}" width="{sample_rate}" height="{sample_rate}" fill="rgb({r},{g},{b})" opacity="{a/255:.2f}"/>\n'
        
        svg_content += '</svg>'
        
        # 6. 保存 SVG
        with open(svg_path, 'w', encoding='utf-8') as f:
            f.write(svg_content)
        
        print(f"✅ 转换成功: {svg_path}")
        if monochrome:
            print("   模式: 单色（可跟随主题颜色变化）")
        else:
            print("   模式: 彩色（保留原始颜色）")
        
        return True
        
    except Exception as e:
        print(f"❌ 转换失败: {e}")
        return False

def convert_png_to_svg_potrace(png_path, svg_path, monochrome=True):
    """
    使用 Potrace 转换（效果更好，但需要安装 Potrace）
    """
    try:
        # 1. 打开 PNG 图片
        img = Image.open(png_path)
        
        # 2. 转换为灰度图
        img = img.convert('L')
        
        # 3. 二值化（黑白）
        threshold = 128
        img = img.point(lambda p: 255 if p > threshold else 0, mode='1')
        
        # 4. 保存为 PBM 格式（Potrace 需要）
        pbm_path = png_path.replace('.png', '.pbm')
        img.save(pbm_path)
        
        # 5. 使用 Potrace 转换为 SVG
        subprocess.run([
            'potrace',
            pbm_path,
            '-s',  # SVG 输出
            '-o', svg_path
        ], check=True)
        
        # 6. 如果是单色模式，移除 SVG 中的 fill 属性
        if monochrome:
            with open(svg_path, 'r', encoding='utf-8') as f:
                svg_content = f.read()
            
            # 移除所有 fill 属性
            svg_content = re.sub(r'\s*fill="[^"]*"', '', svg_content)
            
            with open(svg_path, 'w', encoding='utf-8') as f:
                f.write(svg_content)
        
        # 7. 清理临时文件
        os.remove(pbm_path)
        
        print(f"✅ 转换成功: {svg_path}")
        if monochrome:
            print("   模式: 单色（可跟随主题颜色变化）")
        else:
            print("   模式: 彩色（保留原始颜色）")
        
        return True
        
    except FileNotFoundError:
        print("⚠️  Potrace 未安装，使用简单模式...")
        return False
    except subprocess.CalledProcessError:
        print("⚠️  Potrace 执行失败，使用简单模式...")
        return False
    except Exception as e:
        print(f"❌ 转换失败: {e}")
        return False

def main():
    if len(sys.argv) < 2:
        print("用法: python convert_png_to_svg.py <png文件路径> [--color]")
        print()
        print("示例:")
        print("  python convert_png_to_svg.py assets/app_logo.png")
        print("  python convert_png_to_svg.py assets/app_logo.png --color")
        print()
        print("选项:")
        print("  --color    保留原始颜色（默认为单色模式）")
        sys.exit(1)
    
    png_path = sys.argv[1]
    monochrome = '--color' not in sys.argv
    svg_path = png_path.replace('.png', '_converted.svg')
    
    if not os.path.exists(png_path):
        print(f"❌ 错误: 文件不存在 {png_path}")
        sys.exit(1)
    
    print(f"开始转换: {png_path}")
    print(f"目标文件: {svg_path}")
    print()
    
    # 先尝试使用 Potrace（效果更好）
    success = convert_png_to_svg_potrace(png_path, svg_path, monochrome)
    
    # 如果 Potrace 失败，使用简单方法
    if not success:
        success = convert_png_to_svg_simple(png_path, svg_path, monochrome)
    
    if success:
        print()
        print("📝 下一步:")
        print(f"   1. 将 {svg_path} 重命名为 app_logo.svg")
        print(f"   2. 替换 flutter_tools/assets/app_logo.svg")
        print(f"   3. 重新编译: flutter build windows")

if __name__ == "__main__":
    main()

