package fi.alavesa.nuke;

import org.bukkit.Bukkit;
import org.bukkit.FluidCollisionMode;
import org.bukkit.Location;
import org.bukkit.World;
import org.bukkit.command.Command;
import org.bukkit.command.CommandExecutor;
import org.bukkit.command.CommandSender;
import org.bukkit.command.TabCompleter;
import org.bukkit.entity.Player;
import org.bukkit.util.RayTraceResult;

import java.util.List;

/** /nuke [x y z [world]] - without coordinates the block the player looks at is used. */
final class NukeCommand implements CommandExecutor, TabCompleter {
    private final NukePlugin plugin;
    private final ExplosionService service;

    NukeCommand(NukePlugin plugin, ExplosionService service) {
        this.plugin = plugin;
        this.service = service;
    }

    @Override
    public boolean onCommand(CommandSender sender, Command command, String label, String[] args) {
        if (!sender.hasPermission("nuke.use")) {
            sender.sendMessage("You do not have permission (nuke.use).");
            return true;
        }
        Player player = sender instanceof Player p ? p : null;
        Location target;
        if (args.length == 0) {
            if (player == null) {
                sender.sendMessage("Console usage: /nuke <x> <y> <z> <world>");
                return true;
            }
            double range = plugin.getConfig().getDouble("effect.target-range", 512);
            RayTraceResult hit = player.rayTraceBlocks(range, FluidCollisionMode.NEVER);
            if (hit == null || hit.getHitBlock() == null) {
                sender.sendMessage("No block targeted within " + (int) range + " blocks.");
                return true;
            }
            var b = hit.getHitBlock();
            target = new Location(b.getWorld(), b.getX() + 0.5, b.getY() + 1.0, b.getZ() + 0.5);
        } else if (args.length == 3 || args.length == 4) {
            World world = player != null ? player.getWorld() : null;
            if (args.length == 4) {
                world = Bukkit.getWorld(args[3]);
            }
            if (world == null) {
                sender.sendMessage("Unknown or missing world. Console usage: /nuke <x> <y> <z> <world>");
                return true;
            }
            Location base = player != null ? player.getLocation() : new Location(world, 0, 0, 0);
            try {
                target = new Location(world, coord(args[0], base.getX()), coord(args[1], base.getY()), coord(args[2], base.getZ()));
            } catch (NumberFormatException e) {
                sender.sendMessage("Coordinates must be numbers (or ~ offsets).");
                return true;
            }
        } else {
            sender.sendMessage("Usage: /nuke [x y z [world]]");
            return true;
        }
        service.detonate(target);
        sender.sendMessage(String.format("Detonating at %.1f %.1f %.1f in %s.", target.getX(), target.getY(), target.getZ(), target.getWorld().getName()));
        return true;
    }

    private static double coord(String s, double relativeTo) {
        if (s.startsWith("~")) {
            return relativeTo + (s.length() > 1 ? Double.parseDouble(s.substring(1)) : 0.0);
        }
        return Double.parseDouble(s);
    }

    @Override
    public List<String> onTabComplete(CommandSender sender, Command command, String alias, String[] args) {
        if (args.length >= 1 && args.length <= 3) {
            return List.of("~");
        }
        if (args.length == 4) {
            return Bukkit.getWorlds().stream().map(World::getName).filter(n -> n.startsWith(args[3])).toList();
        }
        return List.of();
    }
}
