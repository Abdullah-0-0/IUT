// Mandelbrot set visualiser using Ebiten.
//
// 0..9					= preset views
// I / Mouse wheel up	= zoom in / zoom in around the cursor
// J / Mouse wheel down = zoom out / zoom out around the cursor
// Arrow keys       	= pan
// Space            	= reset the view
package main

import (
	"errors"
	"fmt"
	"log"
	"math"
	"sync"
	"time"

	"github.com/hajimehoshi/ebiten/v2"
)

//////////////////////////////////////
// Part A : Parallelize Computation //
//////////////////////////////////////
//TODO 1: parallelize render tasks
//TODO 2: Limit number of routines, use producer/worker pattern
//TODO 3.1: Try different groupings of pixels (row, square, etc...)
//TODO 3.2: Compare execution times and explain

func renderPixel(pix []byte, v view, x int, y int) { //TODO 3 : Bind better task
	ci := v.maxIm - float64(y)*v.scale
	cr := v.minRe + float64(x)*v.scale

	r, g, b := colorize(escapeIter(cr, ci))

	pixel := getPixel(pix, x, y)
	pixel[0] = r
	pixel[1] = g
	pixel[2] = b
	pixel[3] = 0xff
}

type pixel struct {
	x int
	y int
}

func renderFrame(v view) []byte {
	start := time.Now()
	pix := make([]byte, width*height*4)
	var attent sync.WaitGroup
	//premier esseai du go routine
	//for x := 0; x < width; x++ {
	//	for y := 0; y < height; y++ {
	//		go renderPixel(pix, v, x, y) //TODO 1: parallelize 2: dispatch workers
	//	}
	//}
	//deuxiemme esseai du go routine
	//declaration du attent var attend sync.WaitGroup ligne 49
	//for x := 0; x < width; x++ {
	//	for y := 0; y < height; y++ {
	//		attent.Add(1)
	//		go func(x int, y int) {
	//			defer attent.Done()
	//			renderPixel(pix, v, x, y) //TODO 1: parallelize 2: dispatch workers
	//		}(x, y)
	//
	//	}
	//
	//}
	//attent.Wait()

	// 2 dispatch workers
	travail := make(chan pixel)
	nbTravail := 4
	for i := 0; i < nbTravail; i++ {
		attent.Add(1)
		func() {
			defer attent.Done()

			for p := range travail {
				renderPixel(pix, v, p.x, p.x)
			}
		}()
	}
	for x := 0; x < width; x++ {
		for y := 0; y < height; y++ {
			//renderPixel(pix, v, x, y) //TODO 1: parallelize 2: dispatch workers
			travail <- pixel{x, y}
		}

	}
	close(travail)
	attent.Wait()
	elapsed := time.Since(start)
	fmt.Printf("frame rendered in %.3f seconds (%d ns)\t", float64(elapsed)/1000000000, elapsed)
	fmt.Printf("view {minRe: %.8f, maxIm: %.8f, scale: %.8f}\n", v.minRe, v.maxIm, v.scale)

	return pix
}

//////////////////////////////////////////
// Part B: Detach Render from Game loop //
//////////////////////////////////////////
//Note: This should fix the bug where a single key press starts multiple renders
//TODO 1: turn done into a channel,
//TODO 2: use routine to put frame in channel
//TODO 3: use select with default case, to check if channel has frame each update without blockings

type Game struct {
	img       *ebiten.Image
	view      view
	initial   view
	rendering bool
	done      frame //TODO: Channel
}

func NewGame() *Game {
	g := &Game{} //init channel
	g.initial = presets[0].view()
	g.startRender(g.initial)
	return g
}

func (g *Game) startRender(v view) {
	g.rendering = true
	g.done = frame{pix: renderFrame(v), view: v} //TODO: do in routine
	g.rendering = false                          //move this to select
}

func (g *Game) getRender() {
	//TODO: non-blocking select
	f := g.done
	if g.img == nil {
		g.img = ebiten.NewImage(width, height)
	}
	g.img.ReplacePixels(f.pix)
	g.view = f.view
	//TODO: non-blocking select
}

////////////////////////////////////
// Part C: Parallelize escapeIter //
////////////////////////////////////
//Note: Bonus

// escapeIter returns the number of iterations before |z| exceeds 2, or maxIter
func escapeIter(cr, ci float64) int {
	var zr, zi float64
	for i := 0; i < maxIter; i++ {
		zr2, zi2 := zr*zr, zi*zi
		if zr2+zi2 > 4 {
			return i
		}
		zi = 2*zr*zi + ci
		zr = zr2 - zi2 + cr
	}
	return maxIter
}

// ///////////////////////////////////
// Nothing below here needs changing//
// ///////////////////////////////////
const (
	width    = 1280
	height   = 720
	maxIter  = 4000
	zoomStep = 0.50
	panStep  = 60
)

func (g *Game) Update() error {
	g.getRender()

	if ebiten.IsKeyPressed(ebiten.KeyEscape) {
		return quit
	}

	if g.rendering || g.img == nil {
		return nil
	}

	nv := g.view
	changed := false
	for i, k := range digitKeys {
		if ebiten.IsKeyPressed(k) {
			nv = presets[i].view()
			changed = true
		}
	}
	step := panStep * nv.scale
	if ebiten.IsKeyPressed(ebiten.KeyLeft) {
		nv.minRe -= step
		changed = true
	}
	if ebiten.IsKeyPressed(ebiten.KeyRight) {
		nv.minRe += step
		changed = true
	}
	if ebiten.IsKeyPressed(ebiten.KeyUp) {
		nv.maxIm += step
		changed = true
	}
	if ebiten.IsKeyPressed(ebiten.KeyDown) {
		nv.maxIm -= step
		changed = true
	}
	if ebiten.IsKeyPressed(ebiten.KeyI) {
		nv = nv.zoomed(width/2, height/2, 0.1)
		changed = true
	}
	if ebiten.IsKeyPressed(ebiten.KeyJ) {
		nv = nv.zoomed(width/2, height/2, -0.1)
		changed = true
	}
	if _, wheel := ebiten.Wheel(); wheel != 0 {
		mx, my := ebiten.CursorPosition()
		nv = nv.zoomed(mx, my, wheel)
		changed = true
	}

	if changed {
		g.startRender(nv)
	}
	return nil
}

// view maps pixel coordinates to the complex plane.
type view struct {
	minRe float64 // real part at the left edge (x = 0)
	maxIm float64 // imaginary part at the top edge (y = 0)
	scale float64 // complex units per pixel
}
type preset struct {
	name   string
	re, im float64
	width  float64
}

var presets = [10]preset{
	{"full set", -0.5, 0, 3.5},
	{"mini mandelbrot", -1.786, 0, 0.002},
	{"seahorse valley", -0.745, 0.113, 0.02},
	{"deep seahorse", -0.743643887037151, 0.131825904205330, 1e-5},
	{"elephant valley", 0.25023749, 0, 0.0001},
	{"deep elephant valley", 0.25023749, 0.00000720, 1e-6},
	{"double spiral", -0.761574, -0.0847596, 0.005},
	{"triple spiral", -0.088, 0.654, 0.01},
	{"cardioid interior", 0, 0, 0.3},
	{"fast escape", 1, 1, 0.5},
}

func (p preset) view() view {
	scale := p.width / width
	return view{
		minRe: p.re - p.width/2,
		maxIm: p.im + float64(height)/2*scale,
		scale: scale,
	}
}

// frame is the result of a finished render.
// pix = [r1,g2,b3,a1,r2,g2,b2,a2,...]
type frame struct {
	pix  []byte // RGBA, width*height*4
	view view   // the view this image was rendered for
}

func getPixel(pix []byte, x int, y int) []byte {
	return pix[y*4*width+x*4 : y*4*width+x*4+4]
}

// colorize turns an iteration count into RGB.
func colorize(iter int) (r, g, b byte) {
	if iter >= maxIter {
		return 0, 0, 0
	}
	t := float64(iter) / maxIter
	r = byte(9 * (1 - t) * t * t * t * 255)
	g = byte(15 * (1 - t) * (1 - t) * t * t * 255)
	b = byte(8.5 * (1 - t) * (1 - t) * (1 - t) * t * 255)
	// r = byte(9*iter % 256)
	// g = byte(7*iter % 256)
	// b = byte(5*iter % 256)
	return
}

func (v view) zoomed(mx, my int, wheel float64) view {
	newScale := v.scale * math.Pow(zoomStep, wheel)
	re := v.minRe + float64(mx)*v.scale
	im := v.maxIm - float64(my)*v.scale
	return view{
		minRe: re - float64(mx)*newScale,
		maxIm: im + float64(my)*newScale,
		scale: newScale,
	}
}

func (g *Game) Draw(screen *ebiten.Image) {
	if g.img != nil {
		screen.DrawImage(g.img, nil)
	}
}

func (g *Game) Layout(outsideWidth, outsideHeight int) (int, int) {
	return width, height
}

var digitKeys = [10]ebiten.Key{
	ebiten.Key0, ebiten.Key1, ebiten.Key2, ebiten.Key3, ebiten.Key4,
	ebiten.Key5, ebiten.Key6, ebiten.Key7, ebiten.Key8, ebiten.Key9,
}

var quit = errors.New("quit")

func main() {
	ebiten.SetWindowSize(width, height)
	ebiten.SetWindowTitle("R305 2025-2026 Mandelbrot")
	if err := ebiten.RunGame(NewGame()); err != nil && err != quit {
		log.Fatal(err)
	}
}
