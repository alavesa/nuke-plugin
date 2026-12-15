package fi.alavesa.nuke;

import io.papermc.paper.datacomponent.DataComponentTypes;
import io.papermc.paper.datacomponent.item.CustomModelData;
import org.bukkit.Color;
import org.bukkit.Location;
import org.bukkit.Material;
import org.bukkit.World;
import org.bukkit.entity.Display;
import org.bukkit.entity.ItemDisplay;
import org.bukkit.entity.Player;
import org.bukkit.inventory.ItemStack;
import org.bukkit.scheduler.BukkitTask;

import java.util.List;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Spawns the explosion: one ItemDisplay whose item (custom_model_data colour 0) carries the start tick, plus the
 * delayed per-player screen shake. The explosion itself is purely visual: no vanilla explosion is created, so
 * no block, entity or light is touched.
 */
final class ExplosionService {
    static final int SHAKE_AT_TICKS = 45;        // 2.25 s: halfway into the 4.5 s effect
    static final int SHAKE_LEVELS = 9;
    static final int SHAKE_LEVEL_TICKS = 5;      // 9 * 5 = 45 ticks, the second half

    private final NukePlugin plugin;
    private final Set<ItemDisplay> active = ConcurrentHashMap.newKeySet();
    private final Set<BukkitTask> tasks = ConcurrentHashMap.newKeySet();

    ExplosionService(NukePlugin plugin) {
        this.plugin = plugin;
    }

    void detonate(Location at) {
        World world = at.getWorld();
        var cfg = plugin.getConfig();
        int lead = Math.max(0, cfg.getInt("effect.start-lead-ticks", 3));
        long startTick = Math.floorMod(world.getGameTime() + lead, 24000L);

        ItemStack stack = new ItemStack(Material.PAPER);
        stack.setData(DataComponentTypes.ITEM_MODEL, NukePlugin.key("explosion"));
        stack.setData(DataComponentTypes.CUSTOM_MODEL_DATA,
                CustomModelData.customModelData().addColor(Color.fromRGB((int) startTick)).build());

        ItemDisplay display = world.spawn(at, ItemDisplay.class, d -> {
            d.setItemStack(stack);
            d.setItemDisplayTransform(ItemDisplay.ItemDisplayTransform.NONE);
            d.setBillboard(Display.Billboard.FIXED);
            d.setDisplayWidth(0f);   // 0 x 0 disables frustum culling: the quads are moved by the shader
            d.setDisplayHeight(0f);
            d.setViewRange((float) cfg.getDouble("effect.view-range", 8.0));
            d.setShadowRadius(0f);
            d.setInterpolationDuration(0);
            d.setTeleportDuration(0);
            d.setPersistent(false);
            d.setInvulnerable(true);
        });
        active.add(display);

        schedule(lead + cfg.getInt("effect.lifetime-ticks", 104), () -> {
            active.remove(display);
            if (display.isValid()) {
                display.remove();
            }
        });

        if (cfg.getBoolean("shake.enabled", true)) {
            scheduleShake(at, lead);
        }
    }

    private void scheduleShake(Location at, int lead) {
        var cfg = plugin.getConfig();
        double radius = cfg.getDouble("shake.radius", 400);
        double strong = cfg.getDouble("shake.strong-within", 120);
        double medium = cfg.getDouble("shake.medium-within", 240);
        World world = at.getWorld();
        schedule(lead + SHAKE_AT_TICKS, () -> {
            for (Player p : world.getPlayers()) {
                double d = p.getLocation().distance(at);
                if (d > radius) {
                    continue;
                }
                int gain = d <= strong ? 3 : d <= medium ? 2 : 1;
                playShake(p, gain);
            }
        });
    }

    private void playShake(Player player, int gain) {
        for (int level = 1; level <= SHAKE_LEVELS; level++) {
            int lv = level;
            schedule((lv - 1) * SHAKE_LEVEL_TICKS, () -> {
                if (!player.isOnline()) {
                    return;
                }
                var fx = player.postEffects();
                if (lv > 1) {
                    fx.remove(NukePlugin.key("shake_" + gain + "_" + (lv - 1)));
                }
                fx.add(NukePlugin.key("shake_" + gain + "_" + lv));
                fx.update();
            });
        }
        schedule(SHAKE_LEVELS * SHAKE_LEVEL_TICKS, () -> {
            if (!player.isOnline()) {
                return;
            }
            player.postEffects().remove(NukePlugin.key("shake_" + gain + "_" + SHAKE_LEVELS));
            player.postEffects().update();
        });
    }

    private void schedule(long delayTicks, Runnable run) {
        BukkitTask[] self = new BukkitTask[1];
        self[0] = plugin.getServer().getScheduler().runTaskLater(plugin, () -> {
            tasks.remove(self[0]);
            run.run();
        }, delayTicks);
        tasks.add(self[0]);
    }

    void shutdown() {
        tasks.forEach(BukkitTask::cancel);
        tasks.clear();
        for (ItemDisplay d : active) {
            if (d.isValid()) {
                d.remove();
            }
        }
        active.clear();
        for (Player p : plugin.getServer().getOnlinePlayers()) {
            for (int gain = 1; gain <= 3; gain++) {
                for (int lv = 1; lv <= SHAKE_LEVELS; lv++) {
                    p.postEffects().remove(NukePlugin.key("shake_" + gain + "_" + lv));
                }
            }
            p.postEffects().update();
        }
    }

    List<String> debugActive() {
        return active.stream().map(d -> d.getLocation().toString()).toList();
    }
}
